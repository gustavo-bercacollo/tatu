-- Testes da issue #336. Rodar no SQL Editor DEPOIS da migração
-- 20261223000005: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid;
  velho uuid; novo uuid; comretorno uuid; andando uuid;
  em timestamptz;
begin
  insert into auth.users (id, email) values (u, 'teste-336@exemplo.com'),
                                            (v, 'outro-336@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste' where id = cli;
  update public.pessoas set nome = 'Beto Teste' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-336-a', 'fcm'), (pro, 'teste-336-b', 'fcm');

  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em)
    values (cli, pro, 'velho', 'Encanador', 'aguardando_confirmacao', now() - interval '121 minutes')
    returning id into velho;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em)
    values (cli, pro, 'novo', 'Encanador', 'aguardando_confirmacao', now() - interval '119 minutes')
    returning id into novo;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em)
    values (cli, pro, 'retorno', 'Encanador', 'aguardando_confirmacao', now() - interval '5 hours')
    returning id into comretorno;
  insert into public.retornos (pedido_id, cliente_id, profissional_id, motivo, situacao, retido, valor_centavos)
    values (comretorno, cli, pro, 'Ficou mal feito', 'aguardando', true, 15000);
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao)
    values (cli, pro, 'andando', 'Encanador', 'em_servico') returning id into andando;

  insert into public.conversas (cliente_id, profissional_id) values (cli, pro)
    on conflict do nothing;

  perform private.confirmar_sozinho();
  if not exists (select 1 from public.pedidos where id = velho and situacao = 'concluido'
                 and concluido_em is not null and confirmado_sozinho) then
    r := r || 'não confirmou depois de 2 h; '; end if;
  if (select situacao from public.pedidos where id = novo) <> 'aguardando_confirmacao' then
    r := r || 'confirmou antes de 2 h; '; end if;
  if (select situacao from public.pedidos where id = comretorno) <> 'aguardando_confirmacao' then
    r := r || 'confirmou com retorno aberto; '; end if;
  if (select situacao from public.pedidos where id = andando) <> 'em_servico' then
    r := r || 'mexeu em outro; '; end if;

  -- Os dois avisados, uma vez, só do que foi confirmado.
  perform private.confirmar_sozinho();
  if (select count(*) from public.avisos_push where pessoa_id = cli
        and titulo = 'Serviço de Beto confirmado' and dados ->> 'pedido' = velho::text) <> 1
     or (select count(*) from public.avisos_push where pessoa_id = pro
        and titulo = 'Serviço de Ana confirmado' and dados ->> 'pedido' = velho::text) <> 1
     or (select count(*) from public.avisos_push
        where pessoa_id in (cli, pro) and titulo like 'Serviço de % confirmado') <> 2 then
    r := r || 'avisos; '; end if;

  -- "Sim, confirmar" logo depois: já está feito, e a hora não muda.
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-336@exemplo.com')::text, true);
  select concluido_em into em from public.pedidos where id = velho;
  begin
    perform public.confirmar_conclusao(velho);
  exception when others then r := r || 'confirmar de novo deu erro; ';
  end;
  if (select concluido_em from public.pedidos where id = velho) <> em then
    r := r || 'mudou a hora; '; end if;
  perform public.confirmar_conclusao(novo);
  if not exists (select 1 from public.pedidos where id = novo and situacao = 'concluido'
                 and not confirmado_sozinho) then
    r := r || 'confirmar à mão; '; end if;
  begin
    perform public.confirmar_conclusao(andando);
    r := r || 'confirmou sem concluir; ';
  exception when others then null;
  end;

  -- A hora em que o profissional concluiu chega ao app.
  if public.conversa_do_pedido(comretorno, null) ->> 'profissional_concluiu_em' is null
     or public.minhas_conversas() -> 0 -> 'pedido' ? 'profissional_concluiu_em' is not true then
    r := r || 'hora não chega ao app; '; end if;

  -- O profissional não confirma por conta própria.
  perform set_config('request.jwt.claims',
    json_build_object('sub', v, 'email', 'outro-336@exemplo.com')::text, true);
  begin
    perform public.confirmar_conclusao(comretorno);
    r := r || 'profissional confirmou; ';
  exception when others then null;
  end;
  if has_function_privilege('authenticated', 'private.confirmar_sozinho()', 'execute')
     or has_function_privilege('anon', 'private.confirmar_sozinho()', 'execute') then
    r := r || 'permissão aberta; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
