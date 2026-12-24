-- Testes da issue #417. Rodar no SQL Editor DEPOIS da migração
-- 20261224000007: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; conv uuid; p uuid; w uuid; k uuid := gen_random_uuid();
  j jsonb; n int; i int;
  eu_cli text := jsonb_build_object('sub', u, 'role', 'authenticated')::text;
  eu_pro text := jsonb_build_object('sub', v, 'role', 'authenticated')::text;
begin
  insert into auth.users (id, email) values (u, 'teste-417@exemplo.com'), (v, 'pro-417@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Luiza Teste', genero = 'mulher' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-417-a', 'fcm'), (pro, 'teste-417-b', 'fcm');
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro) returning id into conv;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, latitude, longitude, saiu_em, chegou_em, iniciado_em)
    values (cli, pro, 'teste', 'Encanador', 'local', 'chegou', -23.55, -46.63,
      now(), now(), now()) returning id into p;
  insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada, visita_centavos,
      servico_centavos, situacao, vale_ate, criada_em)
    values (p, conv, pro, 'valor', 1, 4000, 5000, 'confirmada', now(), now() - interval '1 hour');
  insert into public.chamados (pedido_id, profissional_id, distancia_km, situacao)
    values (p, pro, 1, 'aceito');

  -- Antes de começar o serviço, não.
  perform set_config('request.jwt.claims', eu_pro, true);
  begin perform public.enviar_valor_no_servico(p, 11000); r := r || 'antes do serviço; ';
  exception when others then if sqlerrm <> 'valor_indisponivel' then r := r || 'antes: ' || sqlerrm || '; '; end if; end;
  update public.pedidos set situacao = 'em_servico' where id = p;

  -- O cliente não manda; menor ou igual ao combinado não vale.
  perform set_config('request.jwt.claims', eu_cli, true);
  begin perform public.enviar_valor_no_servico(p, 11000); r := r || 'cliente mandou; ';
  exception when others then if sqlerrm <> 'pedido_nao_encontrado' then r := r || 'cliente: ' || sqlerrm || '; '; end if; end;
  perform set_config('request.jwt.claims', eu_pro, true);
  begin perform public.enviar_valor_no_servico(p, 5000); r := r || 'aceitou valor igual; ';
  exception when others then if sqlerrm <> 'novo_valor_menor' then r := r || 'igual: ' || sqlerrm || '; '; end if; end;

  -- Manda; o mesmo toque de novo não duplica; outro, com um pendente, não.
  delete from public.avisos_push;
  perform public.enviar_valor_no_servico(p, 11000, k);
  perform public.enviar_valor_no_servico(p, 11000, k);
  select count(*) into n from public.propostas where pedido_id = p and tipo = 'novo_valor';
  if n <> 1 then r := r || 'duplicou: ' || n || '; '; end if;
  begin perform public.enviar_valor_no_servico(p, 12000, gen_random_uuid()); r := r || 'dois pendentes; ';
  exception when others then if sqlerrm <> 'novo_valor_pendente' then r := r || 'pendente: ' || sqlerrm || '; '; end if; end;
  select count(*) into n from public.avisos_push where pessoa_id = cli
    and titulo = 'Luiza enviou um novo valor' and corpo like 'R$ 150%no total%';
  if n <> 1 then r := r || 'aviso ao cliente: ' || n || ' ' ||
    coalesce((select string_agg(titulo || '/' || corpo, '|') from public.avisos_push), 'nenhum') || '; '; end if;
  select id into w from public.propostas where pedido_id = p and situacao = 'pendente';
  if (select visita_centavos from public.propostas where id = w) <> 4000 then r := r || 'mudou a visita; '; end if;

  -- O profissional não responde pelo cliente.
  begin perform public.responder_valor_no_servico(w, true); r := r || 'profissional confirmou; ';
  exception when others then if sqlerrm <> 'pedido_nao_encontrado' then r := r || 'pro responde: ' || sqlerrm || '; '; end if; end;

  -- Confirma (duas vezes = uma): vale o total novo em todo lugar.
  perform set_config('request.jwt.claims', eu_cli, true);
  perform public.responder_valor_no_servico(w, true);
  perform public.responder_valor_no_servico(w, true);
  select count(*), max(visita_centavos + servico_centavos) into n, i
    from public.propostas where pedido_id = p and situacao = 'confirmada';
  if n <> 1 or i <> 15000 then r := r || 'confirmada: ' || n || '/' || i || '; '; end if;
  if (select situacao from public.pedidos where id = p) <> 'em_servico' then r := r || 'mudou a etapa; '; end if;
  select x into j from jsonb_array_elements(public.minhas_conversas()) x where x->>'id' = conv::text;
  if j->'pedido'->>'servico_centavos' <> '11000' then r := r || 'lista: ' || (j->'pedido'->>'servico_centavos') || '; '; end if;
  select count(*) into n from public.avisos_push where pessoa_id = pro
    and titulo = 'Ana confirmou o novo valor' and corpo not like '%endereço%';
  if n <> 1 or (select count(*) from public.avisos_push where pessoa_id = pro) <> 1 then
    r := r || 'aviso ao profissional: ' || n || '; '; end if;
  begin perform public.responder_valor_no_servico(w, false); r := r || 'recusou o confirmado; ';
  exception when others then if sqlerrm <> 'valor_indisponivel' then r := r || 'recusa tarde: ' || sqlerrm || '; '; end if; end;

  -- Vencido: não confirma e libera outro; não conta como recusa.
  perform set_config('request.jwt.claims', eu_pro, true);
  perform public.enviar_valor_no_servico(p, 16000);
  select id into w from public.propostas where pedido_id = p and situacao = 'pendente';
  update public.propostas set vale_ate = now() - interval '1 second' where id = w;
  perform set_config('request.jwt.claims', eu_cli, true);
  begin perform public.responder_valor_no_servico(w, true); r := r || 'confirmou vencido; ';
  exception when others then if sqlerrm <> 'valor_indisponivel' then r := r || 'vencido: ' || sqlerrm || '; '; end if; end;

  -- Duas recusas: o combinado fica e não manda o terceiro.
  for i in 1..2 loop
    perform set_config('request.jwt.claims', eu_pro, true);
    perform public.enviar_valor_no_servico(p, 17000 + i);
    select id into w from public.propostas where pedido_id = p and situacao = 'pendente';
    perform set_config('request.jwt.claims', eu_cli, true);
    perform public.responder_valor_no_servico(w, false);
  end loop;
  if (select sum(visita_centavos + servico_centavos) from public.propostas
      where pedido_id = p and situacao = 'confirmada') <> 15000 then r := r || 'recusa mudou o combinado; '; end if;
  perform set_config('request.jwt.claims', eu_pro, true);
  begin perform public.enviar_valor_no_servico(p, 20000); r := r || 'terceiro depois de 2 recusas; ';
  exception when others then if sqlerrm <> 'novos_valores_recusados' then r := r || 'limite: ' || sqlerrm || '; '; end if; end;

  -- Concluiu com um pendente: expira e não dá mais para confirmar.
  update public.propostas set situacao = 'expirada' where pedido_id = p and situacao = 'recusada';
  perform public.enviar_valor_no_servico(p, 19000);
  select id into w from public.propostas where pedido_id = p and situacao = 'pendente';
  perform public.concluir_servico(p);
  if (select situacao from public.propostas where id = w) <> 'expirada' then r := r || 'pendente ficou; '; end if;
  perform set_config('request.jwt.claims', eu_cli, true);
  begin perform public.responder_valor_no_servico(w, true); r := r || 'confirmou depois de concluir; ';
  exception when others then if sqlerrm <> 'valor_indisponivel' then r := r || 'depois: ' || sqlerrm || '; '; end if; end;

  -- Quem não entrou não chama.
  if has_function_privilege('anon', 'public.enviar_valor_no_servico(uuid, integer, uuid)', 'execute')
     or has_function_privilege('anon', 'public.responder_valor_no_servico(uuid, boolean)', 'execute')
     or has_function_privilege('authenticated', 'private.expirar_valor_no_servico()', 'execute')
  then r := r || 'aberto demais; '; end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
