-- Testes da issue #225. Rodar no SQL Editor DEPOIS da migração
-- 20261216000010: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  outro uuid := gen_random_uuid();
  caso jsonb;
  cid uuid;
  ok boolean;
begin
  insert into auth.users (id, email) values (u, 'teste-225@exemplo.com'),
                                            (outro, 'outro-225@exemplo.com');
  -- A pessoa abre o caso (com o que falou com o assistente).
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-225@exemplo.com')::text, true);
  caso := public.suporte_abrir('cliente', 'Pagamento ou cobrança', null,
    '[{"de":"assistente","texto":"Como posso ajudar?"},{"de":"pessoa","texto":"Cobraram duas vezes"}]');
  cid := (caso ->> 'id')::uuid;
  if jsonb_array_length(caso -> 'mensagens') <> 3 then r := r || 'histórico; '; end if;
  if (select prioridade from public.casos_suporte where casos_suporte.id = cid) <> 1 then
    r := r || 'cobrança deveria ser urgente; ';
  end if;
  -- Abrir de novo devolve o mesmo caso.
  if (public.suporte_abrir('cliente', 'Outro', null, '[]') ->> 'id')::uuid <> cid then
    r := r || 'abriu dois casos; ';
  end if;
  perform public.suporte_enviar(cid, 'Ainda está duplicado');

  -- Conta comum não vê a fila nem o caso de outra pessoa.
  begin
    perform public.painel_fila_suporte('esperando');
    r := r || 'conta comum viu a fila; ';
  exception when others then null;
  end;
  perform set_config('request.jwt.claims',
    json_build_object('sub', outro, 'email', 'outro-225@exemplo.com')::text, true);
  if public.suporte_conversa(cid) is not null then r := r || 'outra pessoa leu o caso; '; end if;
  begin
    perform public.suporte_enviar(cid, 'invadindo');
    r := r || 'outra pessoa escreveu no caso; ';
  exception when others then null;
  end;

  -- O time responde e encerra.
  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  ok := exists (select 1 from jsonb_array_elements(public.painel_fila_suporte('esperando')) e
                 where (e ->> 'id')::uuid = cid);
  if not ok then r := r || 'caso fora da fila; '; end if;
  perform public.painel_responder_suporte(cid, 'Já estornei.');
  if (select situacao from public.casos_suporte where casos_suporte.id = cid) <> 'respondido' then
    r := r || 'resposta não marcou; ';
  end if;
  perform public.painel_encerrar_suporte(cid);

  -- A pessoa vê a resposta e o encerramento.
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-225@exemplo.com')::text, true);
  caso := public.suporte_conversa(cid);
  if caso ->> 'situacao' <> 'encerrado' then r := r || 'encerrar; '; end if;
  if not exists (select 1 from jsonb_array_elements(caso -> 'mensagens') m
                  where m ->> 'de' = 'time' and m ->> 'texto' = 'Já estornei.') then
    r := r || 'resposta não chegou; ';
  end if;
  if public.suporte_meu_caso('cliente') is not null then r := r || 'encerrado ainda aberto; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
