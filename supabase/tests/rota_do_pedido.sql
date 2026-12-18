-- Testes da issue #262. Rodar no SQL Editor DEPOIS da migração
-- 20261218000004: termina com erro de propósito, então nada fica gravado.
do $$
declare
  d public.pedidos; cli uuid; pro uuid; r text := ''; j jsonb; n int;
begin
  select * into d from public.pedidos
    where situacao = 'concluido' and modo = 'local' and latitude is not null
    order by criado_em desc limit 1;
  select auth_id into cli from public.acessos where pessoa_id = d.cliente_id limit 1;
  select auth_id into pro from public.acessos where pessoa_id = d.profissional_id limit 1;
  update public.pedidos set situacao = 'a_caminho' where id = d.id;

  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  r := r || ' cliente_nao_busca=' || (not public.pode_buscar_rota(d.id));
  r := r || ' cliente_nao_grava=' || (public.guardar_rota(d.id, 'abcd', 1, 1) is null);

  perform set_config('request.jwt.claims', json_build_object('sub', pro, 'role', 'authenticated')::text, true);
  r := r || ' pro_busca=' || public.pode_buscar_rota(d.id);
  r := r || ' v1=' || (public.guardar_rota(d.id, 'abcd', 1000, 200) = 1);
  for i in 1..9 loop n := public.guardar_rota(d.id, 'efgh', 900, 180); end loop;
  r := r || ' v10=' || (n = 10);
  r := r || ' v11_barrada=' || (public.guardar_rota(d.id, 'x1', 1, 1) is null);
  r := r || ' busca_apos_10=' || (not public.pode_buscar_rota(d.id));

  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  j := public.rota_do_pedido(d.id);
  r := r || ' cliente_le=' || (j->>'linha' = 'efgh' and (j->>'versao')::int = 10);
  perform set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
  r := r || ' estranho_nao_le=' || (public.rota_do_pedido(d.id) is null);

  update public.pedidos set situacao = 'chegou' where id = d.id;
  r := r || ' apagou=' || (not exists (select 1 from public.rotas_do_pedido where pedido_id = d.id));

  update public.pedidos set situacao = 'a_caminho' where id = d.id;
  perform set_config('request.jwt.claims', json_build_object('sub', pro, 'role', 'authenticated')::text, true);
  update public.configuracoes set valor = 1 where chave = 'rotas_dia_total';
  r := r || ' limite_do_dia=' || (not public.pode_buscar_rota(d.id));
  raise exception 'RESULTADO%', r;
end $$;
