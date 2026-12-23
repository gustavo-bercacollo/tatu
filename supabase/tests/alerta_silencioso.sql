-- Testes da issue #333. Rodar no SQL Editor DEPOIS da migração
-- 20261223000003: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  outro uuid := gen_random_uuid();
  eu uuid; ele uuid;
  ped uuid; alheio uuid;
  a uuid; b uuid;
  j jsonb;
begin
  insert into auth.users (id, email) values (u, 'teste-333@exemplo.com'),
                                            (outro, 'outro-333@exemplo.com');
  select pessoa_id into eu from public.acessos where auth_id = u;
  select pessoa_id into ele from public.acessos where auth_id = outro;
  update public.pessoas set nome = 'Ana Teste' where id = eu;
  update public.pessoas set nome = 'Beto Teste' where id = ele;
  insert into public.profissionais (pessoa_id) values (ele);
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao)
    values (eu, ele, 'teste', 'Encanador', 'em_servico') returning id into ped;
  insert into public.enderecos_do_pedido (pedido_id, rua, numero)
    values (ped, 'Rua Teste', '10');
  insert into public.pedidos (cliente_id, descricao, profissao)
    values (ele, 'de outra pessoa', 'Pintor') returning id into alheio;

  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-333@exemplo.com')::text, true);
  -- Pedido de outra pessoa não entra: vale o aberto de quem pediu ajuda.
  a := public.acionar_alerta('cliente', alheio);
  if (select pedido_id from public.alertas_seguranca where id = a) is distinct from ped then
    r := r || 'pedido errado; ';
  end if;
  if public.acionar_alerta('cliente', ped) <> a then r := r || 'abriu dois; '; end if;
  if not public.posicao_do_alerta(a, -23.5, -46.6) then r := r || 'posição; '; end if;
  if jsonb_array_length(public.meus_alertas()) <> 1 then r := r || 'meus_alertas; '; end if;
  begin
    perform public.painel_alertas();
    r := r || 'conta comum viu os alertas; ';
  exception when others then null;
  end;
  begin
    perform public.painel_tratar_alerta(a);
    r := r || 'conta comum tratou; ';
  exception when others then null;
  end;

  -- A outra pessoa do atendimento não vê, não mexe e não encerra.
  perform set_config('request.jwt.claims',
    json_build_object('sub', outro, 'email', 'outro-333@exemplo.com')::text, true);
  if jsonb_array_length(public.meus_alertas()) <> 0 then r := r || 'outro viu; '; end if;
  if public.posicao_do_alerta(a, 0, 0) then r := r || 'outro mudou a posição; '; end if;
  perform public.encerrar_alerta(a);
  if (select encerrado_em from public.alertas_seguranca where id = a) is not null then
    r := r || 'outro encerrou; ';
  end if;
  if has_table_privilege('authenticated', 'public.alertas_seguranca', 'select')
     or has_function_privilege('anon', 'public.acionar_alerta(text, uuid)', 'execute') then
    r := r || 'permissão aberta; ';
  end if;

  -- "Estou bem": para a posição, mas o time ainda vê.
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-333@exemplo.com')::text, true);
  perform public.encerrar_alerta(a);
  if public.posicao_do_alerta(a, 1, 1) then r := r || 'posição depois do fim; '; end if;

  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  select e into j from jsonb_array_elements(public.painel_alertas()) e
   where (e ->> 'id')::uuid = a;
  if j is null or j ->> 'nome' <> 'Ana Teste' or j ->> 'outro_nome' <> 'Beto Teste'
     or (j ->> 'latitude')::float <> -23.5 or j ->> 'endereco' not like 'Rua Teste, 10%'
     or j ->> 'encerrado_em' is null then
    r := r || 'painel; ';
  end if;
  perform public.painel_tratar_alerta(a);
  if exists (select 1 from jsonb_array_elements(public.painel_alertas()) e
              where (e ->> 'id')::uuid = a) then
    r := r || 'tratado ainda na fila; ';
  end if;

  -- Pedir ajuda de novo abre outro.
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-333@exemplo.com')::text, true);
  b := public.acionar_alerta('cliente');
  if b = a then r := r || 'não abriu outro; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
