-- Testes da issue #202 (Painel do time). Rodar no SQL Editor DEPOIS da
-- migração 20261216000006: termina com erro de propósito, então nada fica
-- gravado. A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  p uuid;
  j jsonb;
  ok boolean;
begin
  insert into public.pessoas (nome) values ('Teste Painel') returning id into p;
  insert into public.profissionais (pessoa_id) values (p);  -- em_analise

  -- Conta comum: não lê nada e não decide nada.
  perform set_config('request.jwt.claims', '{"email":"qualquer@gmail.com"}', true);
  if (public.painel_quem_sou() ->> 'time')::boolean then r := r || 'comum é do time; '; end if;
  begin
    perform public.casos_revisao('esperando'); r := r || 'comum leu a fila; ';
  exception when others then
    if sqlerrm <> 'sem_acesso' then r := r || 'fila: ' || sqlerrm || '; '; end if;
  end;
  begin
    perform public.caso_revisao(p); r := r || 'comum leu o caso; ';
  exception when others then null; end;
  begin
    perform public.decidir_caso(p, 'aprovar'); r := r || 'comum decidiu; ';
  exception when others then null; end;

  -- Time: vê o caso na fila e no detalhe.
  perform set_config('request.jwt.claims', '{"email":"Gustavo@AppTatu.com.br"}', true);
  if not (public.painel_quem_sou() ->> 'time')::boolean then r := r || 'time não entra; '; end if;
  j := public.casos_revisao('esperando');
  if not exists (select 1 from jsonb_array_elements(j) e where e ->> 'pessoa_id' = p::text) then
    r := r || 'caso fora da fila; ';
  end if;
  if public.caso_revisao(p) ->> 'nome' <> 'Teste Painel' then r := r || 'detalhe; '; end if;

  -- Recusar sem motivo: não pode.
  ok := false;
  begin
    perform public.decidir_caso(p, 'recusar', '  ');
  exception when others then ok := sqlerrm = 'motivo_obrigatorio'; end;
  if not ok then r := r || 'recusou sem motivo; '; end if;

  -- Pedir selfie de novo: libera nova tentativa (H2 no app).
  perform public.decidir_caso(p, 'pedir_selfie');
  if (select verificacao from public.profissionais where pessoa_id = p) <> 'recusada_corrigivel' then
    r := r || 'pedir selfie; ';
  end if;
  -- Já decidido: não decide de novo.
  ok := false;
  begin
    perform public.decidir_caso(p, 'aprovar');
  exception when others then ok := sqlerrm = 'caso_ja_decidido'; end;
  if not ok then r := r || 'decidiu caso já decidido; '; end if;

  -- Volta à análise e aprova: libera o profissional.
  update public.profissionais set verificacao = 'em_analise' where pessoa_id = p;
  perform public.decidir_caso(p, 'aprovar');
  if (select verificacao from public.profissionais where pessoa_id = p) <> 'aprovada' then
    r := r || 'aprovar; ';
  end if;

  -- Tudo registrado: quem, quando, o quê.
  if (select count(*) from public.decisoes_revisao
       where pessoa_id = p and decidido_por = 'gustavo@apptatu.com.br') <> 2 then
    r := r || 'registro das decisões; ';
  end if;
  if not exists (select 1 from pg_policies where policyname = 'verificacao_time_ver') then
    r := r || 'política das fotos; ';
  end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
