-- Testes da issue #334. Rodar no SQL Editor DEPOIS da migração
-- 20261224000002: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid(); w uuid := gen_random_uuid();
  cli uuid; pro uuid; alheio uuid;
  trab uuid; feito uuid; meu uuid; busca uuid; conv uuid;
  d public.pedidos;
  j jsonb;
begin
  insert into auth.users (id, email) values (u, 'teste-334@exemplo.com'),
    (v, 'outro-334@exemplo.com'), (w, 'alheio-334@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  select pessoa_id into alheio from public.acessos where auth_id = w;
  update public.pessoas set nome = 'Ana Teste' where id = cli;
  update public.pessoas set nome = 'Beto Teste' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao, online, posicao, posicao_em)
    values (pro, 'aprovada', true, extensions.st_setsrid(extensions.st_makepoint(-46.6, -23.5), 4326)::extensions.geography, now());
  insert into public.profissoes_do_profissional (profissional_id, profissao)
    values (pro, 'Encanador');
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro)
    returning id into conv;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao)
    values (cli, pro, 'trabalhando', 'Encanador', 'em_servico') returning id into trab;

  -- Antes: o pedido novo chega a ele (prova que o teste do bloqueio vale).
  insert into public.pedidos (cliente_id, descricao, profissao, latitude, longitude)
    values (cli, 'antes', 'Encanador', -23.5, -46.6) returning id into busca;
  update public.pedidos set situacao = 'cancelado' where id = trab;
  perform private.distribuir_agora(busca);
  if not exists (select 1 from public.chamados where pedido_id = busca and profissional_id = pro) then
    r := r || 'sem bloqueio não chegou; '; end if;
  update public.pedidos set situacao = 'cancelado' where id = busca;
  update public.pedidos set situacao = 'em_servico' where id = trab;

  -- Quem não é do atendimento não encerra nada, em nenhum modo.
  perform set_config('request.jwt.claims',
    json_build_object('sub', w, 'email', 'alheio-334@exemplo.com')::text, true);
  begin
    perform public.sair_do_atendimento('cliente', trab);
    r := r || 'alheio saiu; ';
  exception when others then null;
  end;
  begin
    perform public.sair_do_atendimento('cliente');
    r := r || 'sem pedido saiu; ';
  exception when others then null;
  end;

  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-334@exemplo.com')::text, true);
  begin
    perform public.sair_do_atendimento('profissional', trab);
    r := r || 'modo trocado; ';
  exception when others then null;
  end;
  if not private.posso_escrever(conv, trab) then r := r || 'chat antes; '; end if;

  -- A cliente sai no meio do serviço, sem o número do pedido, duas vezes.
  perform public.sair_do_atendimento('cliente');
  perform public.sair_do_atendimento('cliente', trab);
  select * into d from public.pedidos where id = trab;
  if d.situacao <> 'cancelado' or d.cancelado_por <> 'cliente'
     or d.deslocamento_centavos <> 0 or d.cancelado_em is null then
    r := r || 'não encerrou; '; end if;
  if (select count(*) from public.bloqueios where pessoa_id = cli and bloqueada_id = pro) <> 1 then
    r := r || 'não bloqueou; '; end if;
  if (select count(*) from public.alertas_seguranca where pessoa_id = cli and tipo = 'saida') <> 1 then
    r := r || 'caso do time; '; end if;
  if jsonb_array_length(public.meus_alertas()) <> 0 then r := r || 'virou alerta ativo; '; end if;

  -- O bloqueio: chat, "Pedir de novo", quem está perto e a busca.
  if private.posso_escrever(conv, trab) then r := r || 'chat aberto; '; end if;
  if public.da_para_chamar(conv, -23.5, -46.6) ->> 'situacao' <> 'offline' then
    r := r || 'dá para chamar; '; end if;
  insert into public.pedidos (cliente_id, descricao, profissao, latitude, longitude)
    values (cli, 'depois', 'Encanador', -23.5, -46.6) returning id into busca;
  perform private.distribuir_agora(busca);
  if exists (select 1 from public.chamados where pedido_id = busca and profissional_id = pro) then
    r := r || 'chamado foi ao bloqueado; '; end if;
  if not private.bloqueados(pro, cli) then r := r || 'só um sentido; '; end if;
  if private.bloqueados(cli, alheio) then r := r || 'bloqueou outro; '; end if;

  -- O profissional sai: sem falta. E do serviço já concluído, só bloqueia.
  delete from public.bloqueios where pessoa_id = cli;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao)
    values (cli, pro, 'dele', 'Encanador', 'chegou') returning id into meu;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em)
    values (cli, pro, 'feito', 'Encanador', 'aguardando_confirmacao', now()) returning id into feito;
  perform set_config('request.jwt.claims',
    json_build_object('sub', v, 'email', 'outro-334@exemplo.com')::text, true);
  perform public.sair_do_atendimento('profissional', meu);
  perform public.sair_do_atendimento('profissional', feito);
  if (select cancelado_por from public.pedidos where id = meu) is distinct from 'profissional' then
    r := r || 'profissional não saiu; '; end if;
  if exists (select 1 from public.cancelamentos_profissional where profissional_id = pro) then
    r := r || 'contou falta; '; end if;
  if (select situacao from public.pedidos where id = feito) <> 'aguardando_confirmacao' then
    r := r || 'desfez o concluído; '; end if;
  if not private.bloqueados(cli, pro) then r := r || 'profissional não bloqueou; '; end if;

  -- O app não lê os bloqueios nem chama as peças de dentro.
  if has_table_privilege('authenticated', 'public.bloqueios', 'select')
     or has_function_privilege('authenticated', 'private.bloqueados(uuid, uuid)', 'execute')
     or has_function_privilege('anon', 'public.sair_do_atendimento(text, uuid)', 'execute') then
    r := r || 'permissão aberta; '; end if;

  -- O time vê, com quem é a outra pessoa.
  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  select e into j from jsonb_array_elements(public.painel_alertas()) e
   where e ->> 'tipo' = 'saida' and e ->> 'nome' = 'Ana Teste';
  if j is null or j ->> 'outro_nome' <> 'Beto Teste' then r := r || 'painel; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
