-- Testes da issue #280. Rodar no SQL Editor DEPOIS da migração
-- 20261218000008: termina com erro de propósito, então nada fica gravado.
do $$
declare
  d public.pedidos; cli uuid; pro uuid; conv uuid; r text := ''; novo uuid;
  n public.pedidos; j jsonb; v uuid; antes int;
begin
  select * into d from public.pedidos
    where situacao = 'concluido' and modo = 'local' order by criado_em desc limit 1;
  -- Deixa o concluído como o último da dupla e ninguém ocupado.
  update public.pedidos set situacao = 'cancelado'
    where situacao not in ('concluido','cancelado','sem_acordo');
  update public.pedidos set criado_em = now() - interval '1 second' where id = d.id;
  select auth_id into cli from public.acessos where pessoa_id = d.cliente_id limit 1;
  select auth_id into pro from public.acessos where pessoa_id = d.profissional_id limit 1;
  select id into conv from public.conversas
    where cliente_id = d.cliente_id and profissional_id = d.profissional_id;
  select count(*) into antes from public.pedidos;

  -- O cliente não manda valor.
  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  begin
    perform public.enviar_novo_valor(d.id, 'x', 0, 5000);
    r := r || ' cliente_manda=ERRO';
  exception when others then r := r || ' cliente_manda=' || sqlerrm; end;

  perform set_config('request.jwt.claims', json_build_object('sub', pro, 'role', 'authenticated')::text, true);
  perform public.enviar_novo_valor(d.id, 'Troca de registro', 3000, 5000);
  perform public.enviar_novo_valor(d.id, 'Troca do registro', 3000, 7000);
  r := r || ' um_pendente=' || ((select count(*) from public.novos_valores
    where conversa_id = conv and situacao = 'pendente') = 1);
  r := r || ' sem_pedido=' || ((select count(*) from public.pedidos) = antes);
  select id into v from public.novos_valores where conversa_id = conv and situacao = 'pendente';
  begin
    perform public.confirmar_novo_valor(v);
    r := r || ' pro_confirma=ERRO';
  exception when others then r := r || ' pro_confirma=' || sqlerrm; end;

  perform set_config('request.jwt.claims', json_build_object('sub', cli, 'role', 'authenticated')::text, true);
  select x into j from jsonb_array_elements(public.minhas_conversas()) x where x->>'id' = conv::text;
  r := r || ' cliente_ve=' || coalesce(j->'novo_valor'->>'servico_centavos', 'nada');
  novo := public.confirmar_novo_valor(v);
  select * into n from public.pedidos where id = novo;
  r := r || ' pedido=' || (n.situacao = 'valor_confirmado' and n.codigo_porta is not null
    and n.descricao = 'Troca do registro' and n.valor_confirmado_em is not null);
  r := r || ' endereco=' || exists (select 1 from public.enderecos_do_pedido where pedido_id = novo);
  r := r || ' repetido=' || (public.confirmar_novo_valor(v) = novo);
  select x into j from jsonb_array_elements(public.minhas_conversas()) x where x->>'id' = conv::text;
  r := r || ' conversa=' || (j->'pedido'->>'id' = novo::text and (j->'pedido'->>'pelo_chat')::boolean
    and j->'pedido'->>'servico_centavos' = '7000' and j->'novo_valor' = 'null'::jsonb);

  perform set_config('request.jwt.claims', json_build_object('sub', pro, 'role', 'authenticated')::text, true);
  j := public.conversa_do_pedido(novo, null);
  r := r || ' pro_ve=' || (j->'endereco'->>'rua' is not null and j->'propostas'->0->>'situacao' = 'confirmada');
  begin
    perform public.enviar_novo_valor(d.id, 'y', 0, 5000);
    r := r || ' com_aberto=ERRO';
  exception when others then r := r || ' com_aberto=' || sqlerrm; end;
  perform public.estou_a_caminho(novo);
  r := r || ' caminho=' || ((select situacao from public.pedidos where id = novo) = 'a_caminho');
  raise exception 'RESULTADO%', r;
end $$;
