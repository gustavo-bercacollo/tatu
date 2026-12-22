-- Testes da issue #268 (Dashboard). Rodar no SQL Editor DEPOIS da migração
-- 20261222000001: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
-- Compara antes e depois, então vale também com o banco já em uso.
do $$
declare
  r text := '';
  cli uuid; pro uuid; tst uuid;
  a uuid; b uuid; c uuid; e uuid; conv uuid;
  x jsonb; y jsonb; z jsonb;
  ok boolean;
begin
  insert into public.time_tatu (email, nome) values ('suporte-teste@apptatu.com.br', 'Suporte');
  insert into public.time_tatu (email, nome, papel)
    values ('gestor-teste@apptatu.com.br', 'Gestor', 'gestor');

  -- Conta comum e suporte não recebem nada, nem chamando direto.
  perform set_config('request.jwt.claims', '{"email":"qualquer@gmail.com"}', true);
  ok := false;
  begin perform public.painel_dashboard('7d');
  exception when others then ok := sqlerrm = 'sem_acesso'; end;
  if not ok then r := r || 'comum leu; '; end if;
  perform set_config('request.jwt.claims', '{}', true);
  ok := false;
  begin perform public.painel_dashboard('7d');
  exception when others then ok := sqlerrm = 'sem_acesso'; end;
  if not ok then r := r || 'sem e-mail leu; '; end if;
  perform set_config('request.jwt.claims', '{"email":"suporte-teste@apptatu.com.br"}', true);
  ok := false;
  begin perform public.painel_dashboard('7d');
  exception when others then ok := sqlerrm = 'sem_acesso'; end;
  if not ok then r := r || 'suporte leu; '; end if;
  if (public.painel_quem_sou() ->> 'gestor')::boolean then r := r || 'suporte é gestor; '; end if;
  if has_function_privilege('anon', 'public.painel_dashboard(text, boolean)', 'execute')
    then r := r || 'anon pode chamar; '; end if;
  if has_function_privilege('authenticated',
       'private.numeros_periodo(timestamptz, timestamptz, boolean)', 'execute')
    then r := r || 'função interna aberta; '; end if;
  if has_table_privilege('authenticated', 'public.contas_teste', 'select')
    then r := r || 'contas de teste abertas; '; end if;

  perform set_config('request.jwt.claims', '{"email":"Gestor-Teste@apptatu.com.br"}', true);
  if not (public.painel_quem_sou() ->> 'gestor')::boolean then r := r || 'gestor não entra; '; end if;
  ok := false;
  begin perform public.painel_dashboard('ano');
  exception when others then ok := sqlerrm = 'dados_invalidos'; end;
  if not ok then r := r || 'período errado; '; end if;

  x := public.painel_dashboard('30d');

  -- 4 pedidos de verdade: concluído, sem ninguém, cancelado a caminho e
  -- liberado depois do aceite. Mais 1 de conta de teste.
  insert into public.pessoas (nome, criada_em) values ('Cliente D', now() - interval '1 minute') returning id into cli;
  insert into public.pessoas (nome, criada_em) values ('Profissional D', now() - interval '1 minute') returning id into pro;
  insert into public.profissionais (pessoa_id, verificacao, criado_em)
    values (pro, 'aprovada', now() - interval '1 minute');
  insert into public.pessoas (nome, email, criada_em)
    values ('Teste D', 'conta-teste-d@exemplo.com', now() - interval '1 minute')
    returning id into tst;
  insert into public.contas_teste (email) values ('conta-teste-d@exemplo.com');
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro) returning id into conv;

  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, bairro,
      situacao, criado_em, aceito_em, valor_confirmado_em, concluido_em)
    values (cli, pro, 'd', 'Profissão D', 'Bairro D', 'concluido', now() - interval '3 hours',
      now() - interval '3 hours' + interval '4 minutes', now() - interval '2 hours', now() - interval '1 second')
    returning id into a;
  insert into public.propostas (pedido_id, conversa_id, autor_id, visita_centavos,
      servico_centavos, situacao, vale_ate)
    values (a, conv, pro, 5000, 15000, 'confirmada', now());
  insert into public.avaliacoes (pedido_id, autor_id, avaliado_id, nota, criada_em)
    values (a, cli, pro, 5, now() - interval '1 second');
  -- A nota do profissional para o cliente não entra na média.
  insert into public.avaliacoes (pedido_id, autor_id, avaliado_id, nota, criada_em)
    values (a, pro, cli, 1, now() - interval '1 second');

  insert into public.pedidos (cliente_id, descricao, profissao, bairro, situacao, criado_em)
    values (cli, 'd', 'Profissão D', 'Bairro D', 'cancelado', now() - interval '1 minute')
    returning id into b;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, bairro,
      situacao, criado_em, aceito_em, valor_confirmado_em, saiu_em, cancelado_em, cancelado_por)
    values (cli, pro, 'd', 'Profissão D', 'Bairro D', 'cancelado', now() - interval '1 minute',
      now(), now(), now(), now(), 'profissional')
    returning id into c;
  insert into public.pedidos (cliente_id, descricao, profissao, bairro, situacao, criado_em)
    values (cli, 'd', 'Profissão D', 'Bairro D', 'pausado', now() - interval '1 hour')
    returning id into e;
  insert into public.chamados (pedido_id, profissional_id, situacao) values (e, pro, 'liberado');
  insert into public.pedidos (cliente_id, descricao, profissao, bairro, situacao, criado_em)
    values (tst, 'd', 'Profissão D', 'Bairro D', 'buscando', now() - interval '1 minute');

  -- Período anterior: concluiu há 40 dias e pediu de novo 5 dias depois.
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao,
      criado_em, aceito_em, concluido_em)
    values (cli, pro, 'd', 'Profissão D', 'concluido', now() - interval '40 days',
      now() - interval '40 days', now() - interval '40 days');
  insert into public.pedidos (cliente_id, descricao, profissao, situacao, criado_em)
    values (cli, 'd', 'Profissão D', 'cancelado', now() - interval '35 days');

  y := public.painel_dashboard('30d');
  z := public.painel_dashboard('30d', true);

  select r || coalesce(string_agg(k || ' deu ' ||
             (coalesce((y -> 'atual' ->> k)::numeric, 0)
              - coalesce((x -> 'atual' ->> k)::numeric, 0)) || ' e não ' || q || '; ', ''), '')
      into r
      from (values ('cadastros', 2), ('novos_profissionais', 1), ('clientes_ativos', 1),
                   ('pedidos', 4), ('aceitos', 3), ('confirmados', 2), ('concluidos', 1),
                   ('sem_ninguem', 1), ('cancelados', 2), ('servicos', 1),
                   ('valor_centavos', 20000), ('comissao_centavos', 2000),
                   ('avaliacoes', 1), ('servicos_avaliados', 1)) v(k, q)
     where coalesce((y -> 'atual' ->> k)::numeric, 0)
           - coalesce((x -> 'atual' ->> k)::numeric, 0) <> q;
  if coalesce((y #>> '{atual,cancelados_por,profissional}')::int, 0)
     - coalesce((x #>> '{atual,cancelados_por,profissional}')::int, 0) <> 1
    then r := r || 'cancelado por; '; end if;
  if coalesce((y #>> '{atual,cancelados_etapa,busca}')::int, 0)
     - coalesce((x #>> '{atual,cancelados_etapa,busca}')::int, 0) <> 1
    or coalesce((y #>> '{atual,cancelados_etapa,a_caminho}')::int, 0)
     - coalesce((x #>> '{atual,cancelados_etapa,a_caminho}')::int, 0) <> 1
    then r := r || 'etapa do cancelamento; '; end if;
  if (z #>> '{atual,pedidos}')::int <= (y #>> '{atual,pedidos}')::int
    then r := r || 'conta de teste não separa; '; end if;
  if (y #>> '{agora,em_andamento}')::int - (x #>> '{agora,em_andamento}')::int <> 1
    then r := r || 'em andamento; '; end if;
  if (y #>> '{anterior,pedidos}')::int - (x #>> '{anterior,pedidos}')::int <> 2
    then r := r || 'período anterior; '; end if;
  if (y #>> '{volta,base}')::int - (x #>> '{volta,base}')::int <> 1
     or (y #>> '{volta,voltaram}')::int - (x #>> '{volta,voltaram}')::int <> 1
    then r := r || 'pediu de novo; '; end if;
  if jsonb_array_length(y -> 'por_dia') <> 30
     or jsonb_array_length(public.painel_dashboard('hoje') -> 'por_dia') <> 7
    then r := r || 'dias; '; end if;
  if (select sum((d ->> 'pedidos')::int) from jsonb_array_elements(y -> 'por_dia') d)
     <> (y #>> '{atual,pedidos}')::int then r := r || 'dias não somam o total; '; end if;

  -- Nenhum nome, e-mail nem id de pessoa sai.
  if z::text ~ '(Cliente D|Teste D|Profissional D|@|[0-9a-f]{8}-[0-9a-f]{4}-)'
    then r := r || 'dado pessoal; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
