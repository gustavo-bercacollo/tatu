-- Testes da issue #335. Rodar no SQL Editor DEPOIS da migração
-- 20261224000004: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; conv uuid;
  a uuid; b uuid; c uuid; x uuid; j jsonb; n int;
  -- ~0 m e ~1,1 km do endereço.
  la double precision := -23.55; lo double precision := -46.63; longe double precision := -23.54;
begin
  insert into auth.users (id, email) values (u, 'teste-335@exemplo.com'), (v, 'pro-335@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Luiza Teste', genero = 'mulher' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-335-a', 'fcm'), (pro, 'teste-335-b', 'fcm');
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro) returning id into conv;
  update public.configuracoes set valor = 1 where chave = 'espera_sem_local';

  for n in 1..3 loop
    insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
        modo, situacao, latitude, longitude, saiu_em, chegou_em)
      values (cli, pro, 'teste', 'Encanador', 'local', 'chegou', la, lo,
        now() - interval '30 minutes', now() - interval '3 minutes') returning id into x;
    insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada, visita_centavos,
        servico_centavos, situacao, vale_ate)
      values (x, conv, pro, 'valor', 1, 5000, 13000, 'confirmada', now());
    insert into public.chamados (pedido_id, profissional_id, distancia_km, situacao)
      values (x, pro, 8, 'aceito');
    if n = 1 then a := x; elsif n = 2 then b := x; else c := x; end if;
  end loop;

  -- Outra pessoa não encerra nada.
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated')::text, true);
  begin perform public.encerrar_so_visita(a); r := r || 'cliente encerrou; ';
  exception when others then if sqlerrm <> 'pedido_nao_encontrado' then r := r || 'dono: ' || sqlerrm || '; '; end if; end;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v, 'role', 'authenticated')::text, true);

  -- ---------- Só a visita ----------
  begin perform public.encerrar_so_visita(a); r := r || 'cobrou sem código; ';
  exception when others then if sqlerrm <> 'etapa_invalida' then r := r || 'código: ' || sqlerrm || '; '; end if; end;
  update public.pedidos set situacao = 'em_servico', iniciado_em = now() where id = a;
  update public.propostas set visita_centavos = 0 where pedido_id = a;
  begin perform public.encerrar_so_visita(a); r := r || 'cobrou visita zero; ';
  exception when others then if sqlerrm <> 'sem_visita' then r := r || 'zero: ' || sqlerrm || '; '; end if; end;
  update public.propostas set visita_centavos = 5000 where pedido_id = a;
  if public.encerrar_so_visita(a) <> '{"centavos": 5000}' or public.encerrar_so_visita(a) <> '{"centavos": 5000}' then
    r := r || 'valor da visita; '; end if;
  if not exists (select 1 from public.pedidos where id = a and situacao = 'cancelado'
      and encerramento = 'so_visita' and visita_cobrada_centavos = 5000 and deslocamento_centavos = 0) then
    r := r || 'não encerrou a visita; '; end if;
  if (select count(*) from public.avisos_push where pessoa_id = cli
      and titulo = 'A Luiza encerrou o atendimento' and corpo = 'Você paga só a visita: R$ 50.'
      and dados ->> 'pedido' = a::text) <> 1 then r := r || 'aviso da visita; '; end if;
  if private.visitas_sem_servico(pro) <> 1 then r := r || 'visita sem serviço; '; end if;

  -- ---------- Não apareceu ----------
  begin perform public.cliente_nao_apareceu(b); r := r || 'encerrou com 3 min; ';
  exception when others then if sqlerrm <> 'espera_nao_acabou' then r := r || 'cedo: ' || sqlerrm || '; '; end if; end;
  update public.pedidos set chegou_em = now() - interval '11 minutes' where id = b;
  j := public.esperar_no_endereco(b, la, lo);
  if (j ->> 'espera')::int <> 660 or j ->> 'longe' is not null then r := r || 'espera: ' || j || '; '; end if;
  -- Saiu: o tempo para; volta depois de 2 minutos: os 2 não contam.
  j := public.esperar_no_endereco(b, longe, lo);
  if j ->> 'longe' <> '0' then r := r || 'longe: ' || j || '; '; end if;
  begin perform public.cliente_nao_apareceu(b); r := r || 'encerrou longe; ';
  exception when others then if sqlerrm <> 'longe_do_endereco' then r := r || 'longe: ' || sqlerrm || '; '; end if; end;
  update private.esperas set longe_desde = now() - interval '2 minutes' where pedido_id = b;
  j := public.esperar_no_endereco(b, la, lo);
  if (j ->> 'espera')::int <> 540 then r := r || 'tempo fora contou: ' || j || '; '; end if;
  begin perform public.cliente_nao_apareceu(b); r := r || 'encerrou com 9 min; ';
  exception when others then if sqlerrm <> 'espera_nao_acabou' then r := r || '9 min: ' || sqlerrm || '; '; end if; end;
  update public.pedidos set chegou_em = now() - interval '12 minutes' where id = b;
  if public.cliente_nao_apareceu(b) <> '{"centavos": 1300}' or public.cliente_nao_apareceu(b) <> '{"centavos": 1300}' then
    r := r || 'deslocamento; '; end if;
  if (select count(*) from public.ausencias where cliente_id = cli and profissional_id = pro) <> 1
     or exists (select 1 from public.abandonos where profissional_id = pro) then r := r || 'faltas; '; end if;
  if not exists (select 1 from public.avisos_push where pessoa_id = cli
      and titulo = 'Você não estava no local' and corpo = 'Você paga só o deslocamento: R$ 13.') then
    r := r || 'aviso da ausência; '; end if;

  -- ---------- Longe ----------
  -- Teste: "Cheguei" de longe, nunca visto lá, não é medido.
  j := public.esperar_no_endereco(c, longe, lo);
  if j ->> 'longe' is not null then r := r || 'mediu quem nunca esteve; '; end if;
  -- De verdade (0), é.
  update public.configuracoes set valor = 0 where chave = 'espera_sem_local';
  if private.espera_contada((select d from public.pedidos d where d.id = c)) <> 0 then r := r || 'contou longe; '; end if;
  j := public.esperar_no_endereco(c, longe, lo);
  if j ->> 'longe' <> '0' then r := r || 'não mediu; '; end if;
  update private.esperas set longe_desde = now() - interval '4 minutes' where pedido_id = c;
  perform private.vigiar_esperas();
  if (select situacao from public.pedidos where id = c) <> 'chegou' then r := r || 'encerrou com 4 min; '; end if;
  update private.esperas set longe_desde = now() - interval '5 minutes' where pedido_id = c;
  perform private.vigiar_esperas(); perform private.vigiar_esperas();
  if not exists (select 1 from public.pedidos where id = c and encerramento = 'longe'
      and situacao = 'cancelado' and deslocamento_centavos = 0 and visita_cobrada_centavos = 0) then r := r || 'não encerrou longe; '; end if;
  if (select count(*) from public.abandonos where pedido_id = c) <> 1 then r := r || 'abandono; '; end if;
  if (select count(*) from public.avisos_push where dados ->> 'pedido' = c::text
      and dados ->> 'tela' = 'encerrado') <> 2 then r := r || 'avisos longe; '; end if;
  if public.esperar_no_endereco(c, la, lo) is not null then r := r || 'espera depois do fim; '; end if;
  if exists (select 1 from private.esperas where pedido_id in (a, b, c)) then r := r || 'sobrou espera; '; end if;

  -- ---------- O que os dois veem ----------
  select count(*) into n from jsonb_array_elements(public.meus_servicos()) z where z ->> 'encerramento' is not null;
  if n <> 3 then r := r || 'meus_servicos; '; end if;
  j := public.conversa_do_pedido(a, null) -> 'cancelamento';
  if j ->> 'encerramento' <> 'so_visita' or j ->> 'visita_centavos' <> '5000' then r := r || 'conversa; '; end if;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'role', 'authenticated')::text, true);
  select count(*) into n from jsonb_array_elements(public.meus_pedidos_concluidos()) z
    where z ->> 'encerramento' is not null and z ->> 'cancelado_por' = 'profissional';
  if n <> 3 then r := r || 'concluídos; '; end if;
  perform public.minhas_conversas();
  -- Sem serviço, sem retorno.
  begin perform public.pedir_retorno(a, 'Ficou mal feito', null, '[]', '[]', false); r := r || 'retorno da visita; ';
  exception when others then if sqlerrm <> 'pedido_nao_encontrado' then r := r || 'retorno: ' || sqlerrm || '; '; end if; end;

  if has_table_privilege('authenticated', 'public.ausencias', 'select')
     or has_function_privilege('authenticated', 'private.encerrar_atendimento(uuid, text, integer, numeric, integer)', 'execute')
     or has_function_privilege('anon', 'public.encerrar_so_visita(uuid)', 'execute') then r := r || 'permissões; '; end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
