-- Testes da issue #270. Rodar no SQL Editor DEPOIS da migração
-- 20261218000005: termina com erro de propósito, então nada fica gravado.
do $$
declare
  d public.pedidos; cli uuid; pro uuid; conv uuid; r text := ''; novo uuid;
  n public.pedidos; j jsonb;
begin
  select * into d from public.pedidos
    where situacao = 'concluido' and modo = 'local' and latitude is not null
    order by criado_em desc limit 1;
  update public.pedidos set situacao = 'cancelado'
    where situacao in ('buscando','aguardando_cliente','pausado','negociando');
  select auth_id into cli from public.acessos where pessoa_id = d.cliente_id limit 1;
  select auth_id into pro from public.acessos where pessoa_id = d.profissional_id limit 1;
  select id into conv from public.conversas
    where cliente_id = d.cliente_id and profissional_id = d.profissional_id;
  update public.profissionais set online = true, posicao_em = now()
    where pessoa_id = d.profissional_id;

  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  novo := public.criar_pedido(d.profissao, 'teste 270', 'local', d.bairro, 'Rua Teste, 1', '',
    d.latitude, d.longitude, gen_random_uuid(), conv);
  select * into n from public.pedidos where id = novo;
  r := r || ' so_para=' || (n.so_para_id = d.profissional_id);
  r := r || ' 2min=' || (n.so_para_ate = now() + interval '120 seconds');
  r := r || ' so_ela=' || ((select array_agg(profissional_id) from public.chamados
    where pedido_id = novo) = array[d.profissional_id]);

  perform set_config('request.jwt.claims', json_build_object('sub', pro, 'role', 'authenticated')::text, true);
  j := public.meus_chamados() -> 0;
  r := r || ' chamado=' || (j->>'pedido' = novo::text and (j->>'segundos')::int = 120
    and j->>'de_novo_em' is not null);

  -- Barreira: só de outra pessoa, este profissional não recebe.
  delete from public.chamados where pedido_id = novo;
  update public.pedidos set so_para_id = null where id = novo;
  perform private.distribuir_agora(novo);
  r := r || ' outro_espera=' || (not exists (select 1 from public.chamados where pedido_id = novo));
  -- Passou o tempo: vai para todos.
  update public.pedidos set so_para_ate = now(), criado_em = now() - interval '121 seconds' where id = novo;
  perform private.distribuir_agora(novo);
  r := r || ' depois_todos=' || exists (select 1 from public.chamados where pedido_id = novo);

  -- Recusou: abre na hora.
  update public.pedidos set so_para_id = d.profissional_id, so_para_ate = now() + interval '1 minute' where id = novo;
  perform public.recusar_chamado(novo);
  r := r || ' recusou_abre=' || (select so_para_ate <= now() from public.pedidos where id = novo);

  -- Sem conversa (ou de outra pessoa): pedido normal.
  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  novo := public.criar_pedido(d.profissao, 'teste 270 b', 'local', d.bairro, 'Rua Teste, 1', '',
    d.latitude, d.longitude, gen_random_uuid(), gen_random_uuid());
  r := r || ' normal=' || (select so_para_id is null and so_para_ate is null
    from public.pedidos where id = novo);
  raise exception 'RESULTADO%', r;
end $$;
