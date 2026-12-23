-- Testes da #296 (retorno, regras v98). Rodar DEPOIS da migração
-- 20261222000006. Cria as próprias pessoas e pedidos e termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
-- O tempo passa empurrando as datas do retorno para trás.
do $teste$
declare
  cli uuid; pro uuid; cli2 uuid; ucli uuid := gen_random_uuid();
  upro uuid := gen_random_uuid(); ucli2 uuid := gen_random_uuid();
  utime uuid := gen_random_uuid();
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  tudo jsonb; dois jsonb; amanha9 timestamptz; j jsonb; k jsonb; p uuid; x uuid;
  n int := 0; v int; ult timestamptz; t text; uma jsonb; outra jsonb;
begin
  create function pg_temp.sou(u uuid, e text default null) returns void language sql as
    $f$ select set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated', 'email', e)::text, true) $f$;
  create function pg_temp.ok(c boolean, m text) returns void language plpgsql as
    $f$ begin if c is not true then raise exception 'FALHOU: %', m; end if; end $f$;
  -- Um serviço concluído há [h] horas, de R$ 150.
  create function pg_temp.servico(c uuid, s uuid, h int default 2) returns uuid language plpgsql as $f$
    declare d uuid; v uuid; begin
      perform set_config('request.jwt.claims', '', true);
      insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, concluido_em, iniciado_em)
        values (c, s, 'Tomada', 'Eletricista', 'concluido', now() - make_interval(hours => h), now()) returning id into d;
      insert into public.enderecos_do_pedido (pedido_id, rua, cidade) values (d, 'Rua Teste, 1', 'Rio');
      select id into v from public.conversas where cliente_id = c and profissional_id = s;
      if v is null then
        insert into public.conversas (cliente_id, profissional_id) values (c, s) returning id into v;
      end if;
      insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada, situacao, visita_centavos, servico_centavos, vale_ate)
        values (d, v, s, 'valor', 1, 'confirmada', 3000, 15000, now());
      return d; end $f$;
  create function pg_temp.agir(u uuid, j jsonb, a text, d jsonb default '{}') returns jsonb language plpgsql as
    $f$ begin perform pg_temp.sou(u); return public.agir_no_retorno((j->>'id')::uuid, a, (j->>'versao')::int, d); end $f$;
  -- O mesmo, esperando recusa: devolve o erro.
  create function pg_temp.erro(u uuid, j jsonb, a text, d jsonb default '{}') returns text language plpgsql as
    $f$ begin perform pg_temp.agir(u, j, a, d); return 'aceitou'; exception when others then return sqlerrm; end $f$;
  create function pg_temp.ver(u uuid, j jsonb) returns jsonb language plpgsql as
    $f$ begin perform pg_temp.sou(u); return (select e from jsonb_array_elements(public.ver_retornos()) e where e->>'id' = j->>'id'); end $f$;
  create function pg_temp.passar(j jsonb, i interval) returns void language sql as $f$
    update public.retornos set prazo = prazo - i, marcado_para = marcado_para - i, marcado_em = marcado_em - i,
      chegou_em = chegou_em - i, desfazer_ate = desfazer_ate - i, terminado_em = terminado_em - i,
      pedido_em = pedido_em - i where id = (j->>'id')::uuid $f$;
  create function pg_temp.foto(u uuid, p uuid) returns jsonb language plpgsql as $f$
    declare c text := p || '/' || gen_random_uuid() || '.jpg'; begin
      insert into storage.objects (bucket_id, name, owner_id) values ('retornos', c, u::text);
      return jsonb_build_array(c); end $f$;
  -- A pessoa consegue abrir (ou listar) o arquivo? Passa pelas permissões.
  create function pg_temp.abre(u uuid, c text, e text default null) returns boolean language plpgsql as $f$
    declare b boolean; begin
      perform pg_temp.sou(u, e);
      set local role authenticated;
      select exists (select 1 from storage.objects where bucket_id = 'retornos' and name = c) into b;
      reset role;
      return b; end $f$;
  -- Como o APK de 22/12/2026 manda: {"caminho", "em"}.
  create function pg_temp.foto_apk(u uuid, p uuid) returns jsonb language sql as
    $f$ select jsonb_build_array(jsonb_build_object('caminho', pg_temp.foto(u, p)->>0, 'em', '2020-01-01T00:00:00Z')) $f$;

  insert into auth.users (id, email) values (ucli, 'c@teste.invalid'), (upro, 'p@teste.invalid'), (ucli2, 'c2@teste.invalid'), (utime, 't@teste.invalid');
  insert into public.pessoas (nome, genero, nascimento) values ('Ana Prado', 'mulher', '1990-01-01') returning id into cli;
  insert into public.pessoas (nome, genero, nascimento) values ('Ana Prado', 'mulher', '1990-01-01') returning id into cli2;
  insert into public.pessoas (nome, genero, nascimento) values ('Luiza Souza', 'mulher', '1990-01-01') returning id into pro;
  insert into public.acessos (auth_id, pessoa_id) values (ucli, cli), (upro, pro), (ucli2, cli2)
    on conflict (auth_id) do update set pessoa_id = excluded.pessoa_id;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.time_tatu (email, nome) values ('t@teste.invalid', 'Teste');
  insert into public.aparelhos_push (pessoa_id, tipo, endpoint) values (cli, 'fcm', 'x1' || cli), (pro, 'fcm', 'x2' || pro);

  dois := jsonb_build_array(jsonb_build_object('dia', hoje + 1, 'periodo', 'manha'), jsonb_build_object('dia', hoje + 2, 'periodo', 'tarde'));
  select jsonb_agg(jsonb_build_object('dia', d::date, 'periodo', q)) into tudo
    from generate_series(hoje, hoje + 6, interval '1 day') d, unnest(array['manha', 'tarde', 'noite']) q
    where private.periodo_livre(d::date, q);
  amanha9 := private.no_dia(hoje + 1, 9);

  -- 1. Caminho todo.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', 'Torta', pg_temp.foto(ucli, p), dois, false);
  perform pg_temp.ok(j->>'situacao' = 'aguardando' and (j->>'cobre')::boolean and jsonb_array_length(j->'fotos') = 1, '1 pediu');
  perform pg_temp.ok(pg_temp.erro(upro, j, 'marcar', jsonb_build_object('quando', private.no_dia(hoje + 3, 9))) = 'horario_invalido', '1 hora não oferecida');
  j := pg_temp.agir(upro, j, 'marcar', jsonb_build_object('quando', amanha9));
  perform pg_temp.ok(j->>'situacao' = 'marcado' and j->'endereco'->>'rua' is not null and j->>'codigo' is null, '1 marcou');
  perform pg_temp.ok(pg_temp.ver(ucli, j)->>'codigo' is null, '1 código só a partir de a caminho');
  perform pg_temp.ok(pg_temp.erro(upro, j, 'a_caminho') = 'cedo_demais', '1 cedo demais');
  perform pg_temp.passar(j, amanha9 - now() - interval '1 hour');
  j := pg_temp.agir(upro, j, 'a_caminho');
  k := pg_temp.ver(ucli, j); t := k->>'codigo';
  perform pg_temp.ok(t ~ '^[0-9]{4}$' and j->>'codigo' is null, '1 código só para o cliente');
  perform pg_temp.ok(not private.retorno_a_caminho(gen_random_uuid()) and private.retorno_a_caminho(p), '1 posição no caminho');
  j := pg_temp.agir(upro, j, 'cheguei');
  perform pg_temp.ok(pg_temp.erro(upro, j, 'ninguem_atende') = 'cedo_demais', '8 espera de 10 min');
  k := pg_temp.agir(upro, j, 'codigo', jsonb_build_object('codigo', case t when '0000' then '1111' else '0000' end));
  perform pg_temp.ok((k->>'codigo_errado')::boolean and k->>'situacao' = 'no_local' and k->>'codigo' is null, '1 código errado');
  j := pg_temp.agir(upro, k, 'codigo', jsonb_build_object('codigo', t));
  perform pg_temp.ok(j->>'situacao' = 'arrumando', '1 código leva para arrumando');
  perform pg_temp.ok(pg_temp.erro(upro, j, 'terminei') = 'foto_obrigatoria', '1 terminei exige foto');
  j := pg_temp.agir(upro, j, 'terminei', jsonb_build_object('fotos', pg_temp.foto_apk(upro, p)));
  perform pg_temp.ok(j->>'situacao' = 'conferindo', '1 conferindo');
  -- 13. Desfazer dentro e fora do tempo.
  k := pg_temp.agir(ucli, j, 'ficou');
  perform pg_temp.ok(k->>'situacao' = 'resolvido' and k->>'desfazer_ate' is not null
    and (select dinheiro_em is null from public.retornos where id = (j->>'id')::uuid), '13 ainda não mexeu no dinheiro');
  k := pg_temp.agir(ucli, k, 'desfazer');
  perform pg_temp.ok(k->>'situacao' = 'conferindo' and k->>'prazo' = j->>'prazo'
    and not exists (select 1 from jsonb_array_elements(k->'eventos') e where e->>'tipo' = 'ficou'), '13 desfez');
  k := pg_temp.agir(ucli, k, 'ficou');
  perform pg_temp.passar(k, interval '6 seconds');
  perform pg_temp.ok(pg_temp.erro(ucli, k, 'desfazer') = 'tempo_passou', '13 fora do tempo');
  perform private.vigiar_retornos();
  perform pg_temp.ok((select dinheiro_em is not null and dinheiro_para = 'profissional' from public.retornos where id = (j->>'id')::uuid), '13 valeu');
  k := pg_temp.ver(upro, j);
  perform pg_temp.ok((k->>'selo_voltou')::boolean, 'RN-217 selo');
  begin perform pg_temp.sou(ucli); perform public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false); t := 'aceitou';
  exception when others then t := sqlerrm; end;
  perform pg_temp.ok(t = 'retorno_ja_pedido', 'RN-184 um por serviço');
  -- Nenhum aviso leva o código.
  perform pg_temp.ok(not exists (select 1 from public.avisos_push a, public.retornos r
    where r.pedido_id = p and a.dados->>'pedido' = p::text and (a.titulo || a.corpo) like '%' || r.codigo || '%'), '9 código no aviso');
  perform pg_temp.ok(exists (select 1 from public.avisos_push where dados->>'pedido' = p::text and dados->>'tela' = 'retorno' and titulo = 'A Luiza chegou'), 'aviso chegou');
  -- RN-360: a mesma novidade vai para o aviso no topo, só do lado certo.
  k := pg_temp.ver(upro, j);
  perform pg_temp.ok(k->'aviso'->>'titulo' = 'A Ana disse que ficou bom' and k->'aviso'->>'em' is not null, 'RN-360 aviso do profissional');
  k := pg_temp.ver(ucli, j);
  perform pg_temp.ok(k->'aviso'->>'titulo' = 'Ficou bom agora?', 'RN-360 aviso do cliente');

  -- 2. Marcar todos; a noite do último dia.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Outro motivo', null, null, tudo, false);
  ult := private.no_dia(hoje + 6, 20);
  j := pg_temp.agir(upro, j, 'marcar', jsonb_build_object('quando', ult));
  perform pg_temp.ok((j->>'marcado_para')::timestamptz = ult, '2 última noite');
  -- 5. Cliente muda; sem resposta, o antigo vale; segunda vez não.
  k := pg_temp.agir(ucli, j, 'pedir_mudar', jsonb_build_object('horarios', dois));
  perform pg_temp.ok((k->>'marcado_para')::timestamptz = ult and not (k->>'posso_mudar')::boolean, '5 antigo vale');
  perform pg_temp.ok(pg_temp.erro(upro, j, 'pedir_mudar', jsonb_build_object('horarios', dois)) = 'retorno_mudou', '6 versão velha');
  k := pg_temp.agir(upro, k, 'mudar_outros', jsonb_build_object('horarios', tudo));
  perform pg_temp.ok((k->'mudanca'->>'resposta')::boolean, '5 profissional manda os dele');
  k := pg_temp.agir(ucli, k, 'manter');
  perform pg_temp.ok((k->>'marcado_para')::timestamptz = ult and k->'mudanca' = 'null' and not (k->>'posso_mudar')::boolean, '5 manteve');
  perform pg_temp.ok(pg_temp.erro(ucli, k, 'pedir_mudar', jsonb_build_object('horarios', dois)) = 'etapa_invalida', '5 segunda mudança');
  k := pg_temp.agir(upro, k, 'pedir_mudar', jsonb_build_object('horarios', dois));
  k := pg_temp.agir(ucli, k, 'mudar', jsonb_build_object('quando', amanha9));
  perform pg_temp.ok((k->>'marcado_para')::timestamptz = amanha9, '5 mudou');
  -- Lembretes: véspera uma vez só.
  update public.retornos set marcado_para = now() + interval '20 hours', marcado_em = now() - interval '2 days' where id = (k->>'id')::uuid;
  select count(*) into n from public.avisos_push where dados->>'pedido' = p::text;
  perform private.vigiar_retornos(); perform private.vigiar_retornos();
  perform pg_temp.ok((select count(*) from public.avisos_push where dados->>'pedido' = p::text) = n + 2, 'RN-215 véspera uma vez');
  -- 8. Atraso de 30 min, "Vou esperar", 2 horas sem chegar.
  update public.retornos set marcado_para = now() - interval '31 minutes' where id = (k->>'id')::uuid;
  perform private.vigiar_retornos();
  k := pg_temp.ver(ucli, k);
  perform pg_temp.ok((k->>'atrasado')::boolean and k->>'situacao' = 'marcado', '8 atrasado');
  k := pg_temp.agir(ucli, k, 'vou_esperar');
  update public.retornos set marcado_para = now() - interval '121 minutes' where id = (k->>'id')::uuid;
  perform private.vigiar_retornos();
  k := pg_temp.ver(ucli, k);
  perform pg_temp.ok(k->>'situacao' = 'devolvido' and k->>'fim' = 'nao_veio', '8 não veio');
  perform pg_temp.ok((select count(*) from public.faltas_retorno where profissional_id = pro) = 1, '8 falta');
  perform pg_temp.ok((pg_temp.ver(upro, k)->>'pode_pedir_revisao')::boolean and not (k->>'pode_pedir_revisao')::boolean, 'RN-198 quem pode');

  -- 3. Nenhum serve: cliente escolhe; depois 9, voltar outro dia.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  -- 4. Todos os horários já passaram: ainda dá para mandar os dele.
  update public.retornos set horarios = jsonb_build_array(jsonb_build_object('dia', hoje - 1, 'periodo', 'manha')) where id = (j->>'id')::uuid;
  j := pg_temp.agir(upro, j, 'mandar_horarios', jsonb_build_object('horarios', tudo));
  perform pg_temp.ok(j->>'situacao' = 'escolhendo', '4/3 mandou horários');
  j := pg_temp.agir(ucli, j, 'marcar', jsonb_build_object('quando', amanha9));
  update public.retornos set situacao = 'arrumando' where id = (j->>'id')::uuid;
  j := pg_temp.agir(upro, j, 'voltar_outro_dia', jsonb_build_object('horarios', tudo));
  perform pg_temp.ok(j->>'situacao' = 'escolhendo' and (j->>'volta_extra')::boolean, '9 voltar outro dia');
  j := pg_temp.agir(ucli, j, 'marcar', jsonb_build_object('quando', amanha9));
  perform pg_temp.passar(j, amanha9 - now());
  j := pg_temp.agir(upro, pg_temp.ver(upro, j), 'a_caminho');
  j := pg_temp.agir(upro, j, 'cheguei');
  perform pg_temp.ok(pg_temp.ver(ucli, j)->>'codigo' is not null, '9 código de novo');
  j := pg_temp.agir(upro, j, 'codigo', jsonb_build_object('codigo', pg_temp.ver(ucli, j)->>'codigo'));
  perform pg_temp.ok(pg_temp.erro(upro, j, 'voltar_outro_dia', jsonb_build_object('horarios', tudo)) = 'etapa_invalida', '9 uma vez só');
  -- 10. "Ainda não" e as decisões. RN-191: caso na fila, um e-mail ao time.
  j := pg_temp.agir(upro, j, 'terminei', jsonb_build_object('fotos', pg_temp.foto(upro, p)));
  j := pg_temp.agir(ucli, j, 'ainda_nao');
  -- RN-265: foto de agora. Cada um recebe e abre só as próprias, até 5.
  uma := pg_temp.foto(upro, p);
  perform pg_temp.ok(pg_temp.abre(upro, uma->>0) and not pg_temp.abre(ucli, uma->>0), 'agora: enviada e ainda não registrada é só do dono');
  j := pg_temp.agir(upro, j, 'foto_agora', jsonb_build_object('fotos', uma));
  perform pg_temp.ok(jsonb_array_length(j->'fotos_agora') = 1 and j->'fotos_agora'->0->>'caminho' = uma->>0, 'agora: quem mandou recebe');
  perform pg_temp.ok(strpos(pg_temp.ver(ucli, j)::text, uma->>0) = 0, 'agora: o caminho não vai para o outro');
  perform pg_temp.ok(pg_temp.abre(upro, uma->>0) and not pg_temp.abre(ucli, uma->>0) and not pg_temp.abre(ucli2, uma->>0), 'agora: só o dono abre');
  k := pg_temp.agir(upro, j, 'foto_agora', jsonb_build_object('fotos', uma));
  k := pg_temp.agir(upro, j, 'foto_agora', jsonb_build_object('fotos', jsonb_build_array(jsonb_build_object('caminho', uma->>0))));
  perform pg_temp.ok(jsonb_array_length(k->'fotos_agora') = 1, 'agora: repetida não duplica');
  for v in 1..5 loop
    outra := pg_temp.foto(ucli, p);
    j := pg_temp.agir(ucli, j, 'foto_agora', jsonb_build_object('fotos', outra));
  end loop;
  perform pg_temp.ok(jsonb_array_length(j->'fotos_agora') = 5, 'agora: 5 do cliente, sem contar a do outro');
  perform pg_temp.ok(pg_temp.erro(ucli, j, 'foto_agora', jsonb_build_object('fotos', pg_temp.foto(ucli, p))) = 'fotos_invalidas', 'agora: a 6ª não entra');
  perform pg_temp.ok(jsonb_array_length(pg_temp.agir(ucli, j, 'foto_agora', jsonb_build_object('fotos', outra))->'fotos_agora') = 5, 'agora: repetir a 5ª não dá erro');
  perform pg_temp.ok(pg_temp.abre(ucli, outra->>0) and not pg_temp.abre(upro, outra->>0), 'agora: a do cliente o profissional não abre');
  perform pg_temp.ok(strpos(pg_temp.ver(upro, j)::text, outra->>0) = 0, 'agora: nem recebe o caminho');
  -- As outras fotos continuam para os dois, e o time vê todas.
  perform pg_temp.ok(pg_temp.abre(ucli, j->'foto_pronto'->>'caminho') and pg_temp.abre(upro, j->'foto_pronto'->>'caminho'), 'foto do serviço pronto: os dois abrem');
  perform pg_temp.ok(pg_temp.abre(utime, uma->>0, 't@teste.invalid') and pg_temp.abre(utime, outra->>0, 't@teste.invalid'), 'agora: o time abre as dos dois');
  perform pg_temp.sou(utime, 't@teste.invalid');
  perform pg_temp.ok(jsonb_array_length(public.painel_retorno((j->>'id')::uuid)->'fotos_agora') = 6, 'agora: o painel recebe as 6');
  perform pg_temp.sou(ucli);
  begin perform public.painel_retornos(); t := 'aceitou'; exception when others then t := sqlerrm; end;
  perform pg_temp.ok(t = 'sem_acesso', 'painel só para o time');
  perform pg_temp.ok((select count(*) = 1 from net.http_request_queue where url like '%/avisar-time' and convert_from(body, 'UTF8')::jsonb @> jsonb_build_object('retorno', j->>'id', 'tipo', 'decisao')), 'RN-191 um e-mail ao time');
  perform pg_temp.sou(utime, 't@teste.invalid');
  perform pg_temp.ok(jsonb_array_length(public.painel_retornos()) >= 1 and public.painel_retorno((j->>'id')::uuid)->>'pode_dividir' = 'false', '10 fila');
  begin perform public.painel_decidir_retorno((j->>'id')::uuid, (j->>'versao')::int, 'nao_da_para_saber'); t := 'aceitou'; exception when others then t := sqlerrm; end;
  perform pg_temp.ok(t = 'decisao_invalida', 'RN-266 sem foto não divide');
  perform public.painel_decidir_retorno((j->>'id')::uuid, (j->>'versao')::int, 'tem_defeito');
  j := pg_temp.ver(ucli, j);
  perform pg_temp.ok(j->>'situacao' = 'decidido' and j->>'dinheiro_para' = 'cliente'
    and (select count(*) from public.faltas_retorno where profissional_id = pro) = 2, '10 tem defeito');
  -- "O serviço está certo" → metade e sem defeito.
  foreach t in array array['nao_da_para_saber', 'sem_defeito'] loop
    p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
    j := public.pedir_retorno(p, 'Ficou mal feito', null, pg_temp.foto(ucli, p), dois, false);
    j := pg_temp.agir(upro, j, 'servico_certo', '{"texto": "Testei com a cliente"}');
    perform pg_temp.sou(utime, 't@teste.invalid');
    perform public.painel_decidir_retorno((j->>'id')::uuid, (j->>'versao')::int, t);
    perform pg_temp.ok((select dinheiro_para = case t when 'sem_defeito' then 'profissional' else 'metade' end
      and not contou_falta and dinheiro_em is not null from public.retornos where pedido_id = p), '10 ' || t);
  end loop;

  -- 3b. "Nenhum serve, quero meu dinheiro": sem falta.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  j := pg_temp.agir(upro, j, 'mandar_horarios', jsonb_build_object('horarios', tudo));
  j := pg_temp.agir(ucli, j, 'nenhum_serve');
  perform pg_temp.passar(j, interval '6 seconds'); perform private.vigiar_retornos();
  perform pg_temp.ok((select fim = 'sem_horario' and not contou_falta and situacao = 'devolvido' from public.retornos where pedido_id = p), '3 sem horário');

  -- RN-36: por onde volta (20261222000003). Só o cliente vê; recusado não conta.
  perform pg_temp.ok(pg_temp.ver(ucli, j) ? 'forma_pagamento' and pg_temp.ver(ucli, j)->>'forma_pagamento' is null, 'RN-36 sem pagamento');
  insert into public.pagamentos (pedido_id, cliente_id, profissional_id, metodo, total_centavos, situacao, criado_em)
    values (p, cli, pro, 'pix', 15000, 'cobrado', now()), (p, cli, pro, 'cartao', 15000, 'recusado', now() + interval '1 minute');
  perform pg_temp.ok(pg_temp.ver(ucli, j)->>'forma_pagamento' = 'pix' and pg_temp.ver(upro, j)->>'forma_pagamento' is null, 'RN-36 pix');

  -- 7 e 12. 48 horas em cada estado, com e sem saldo.
  foreach t in array array['aguardando', 'dinheiro_pedido', 'escolhendo', 'conferindo'] loop
    p := pg_temp.servico(cli, pro, 30); perform pg_temp.sou(ucli);     -- mais de 24 h: não retido
    j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, t = 'dinheiro_pedido');
    perform pg_temp.ok(not (j->>'cobre')::boolean, '12 não cobre');
    update public.retornos set situacao = t where pedido_id = p;
    perform pg_temp.passar(j, interval '47 hours 59 minutes'); perform private.vigiar_retornos();
    perform pg_temp.ok((select situacao = t from public.retornos where pedido_id = p), '7 antes do prazo ' || t);
    perform pg_temp.passar(j, interval '2 minutes'); perform private.vigiar_retornos();
    perform pg_temp.ok((select situacao = case t when 'escolhendo' then 'encerrado' when 'conferindo' then 'resolvido' else 'tatu_paga' end
      and contou_falta = (t in ('aguardando', 'dinheiro_pedido')) from public.retornos where pedido_id = p), '7 venceu ' || t);
    perform pg_temp.ok(not exists (select 1 from public.avisos_push where pessoa_id = cli and dados->>'pedido' = p::text
      and titulo || corpo ~ '(voltam para você|estão voltando|dinheiro volta)'), '12 promessa no aviso ' || t);
  end loop;
  -- RN-188: devolveu, ou o Tatu decidiu "tem defeito", sem saldo.
  p := pg_temp.servico(cli, pro, 30); perform pg_temp.sou(ucli);
  k := pg_temp.agir(upro, public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false), 'devolver');
  perform pg_temp.ok(k->>'situacao' = 'tatu_paga' and k->>'fim' = 'devolveu' and k->>'dinheiro_para' = 'tatu_paga'
    and not (k->>'contou_falta')::boolean, '12 devolveu sem saldo');
  p := pg_temp.servico(cli, pro, 30); perform pg_temp.sou(ucli);
  k := pg_temp.agir(upro, public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false), 'servico_certo', '{"texto": "Certo"}');
  perform pg_temp.sou(utime, 't@teste.invalid');
  perform public.painel_decidir_retorno((k->>'id')::uuid, (k->>'versao')::int, 'tem_defeito');
  perform pg_temp.ok((select situacao = 'decidido' and dinheiro_para = 'tatu_paga' and contou_falta from public.retornos where pedido_id = p)
    and exists (select 1 from public.avisos_push where pessoa_id = cli and dados->>'pedido' = p::text
      and titulo = 'O Tatu paga outro eletricista'), '12 tem defeito sem saldo');
  -- RN-198: o time mantém a revisão.
  k := pg_temp.agir(ucli, pg_temp.ver(ucli, j), 'pedir_revisao', '{"texto": "Não vi"}');
  perform pg_temp.sou(utime, 't@teste.invalid');
  perform public.painel_decidir_retorno((k->>'id')::uuid, (k->>'versao')::int, 'manter');
  perform pg_temp.ok(not (pg_temp.ver(ucli, k)->>'pode_pedir_revisao')::boolean, 'RN-198 uma vez');

  -- 8c. Dez minutos na porta. Código bloqueado depois de 3 erros.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  j := pg_temp.agir(upro, j, 'marcar', jsonb_build_object('quando', amanha9));
  perform pg_temp.passar(j, amanha9 - now());
  j := pg_temp.agir(upro, j, 'a_caminho'); j := pg_temp.agir(upro, j, 'cheguei');
  for i in 1..3 loop j := pg_temp.agir(upro, j, 'codigo', '{"codigo": "x"}'); end loop;
  perform pg_temp.ok((j->>'codigo_bloqueado')::boolean and pg_temp.erro(upro, j, 'codigo', '{"codigo": "x"}') = 'codigo_bloqueado', 'RN-167 bloqueia');
  perform pg_temp.passar(j, interval '10 minutes');
  j := pg_temp.agir(upro, j, 'ninguem_atende');
  perform pg_temp.ok(j->>'situacao' = 'ausente' and j->>'dinheiro_para' = 'profissional', '8 ausente');

  -- Dinheiro, devolver, cancelar.
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Cobrou diferente do combinado', null, null, null, true);
  j := pg_temp.agir(upro, j, 'devolver');
  perform pg_temp.ok(j->>'situacao' = 'devolvido' and j->>'fim' = 'devolveu' and not (j->>'contou_falta')::boolean, 'RN-366 devolver');
  p := pg_temp.servico(cli, pro); perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  j := pg_temp.agir(ucli, j, 'quero_dinheiro');
  -- O outro age dentro do "Desfazer": o desfazer deixa de valer.
  k := pg_temp.agir(upro, j, 'servico_certo', '{"texto": "Certo"}');
  perform pg_temp.ok(pg_temp.erro(ucli, j, 'desfazer') = 'retorno_mudou', '6/13 os dois ao mesmo tempo');

  -- RN-207: "Algo errado" antes de confirmar: o serviço só vira concluído
  -- quando o retorno acaba (e não pelo "Desfazer").
  p := pg_temp.servico(cli, pro);
  update public.pedidos set situacao = 'aguardando_confirmacao', concluido_em = null where id = p;
  perform pg_temp.sou(ucli);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  perform pg_temp.ok((select situacao from public.pedidos where id = p) = 'aguardando_confirmacao', 'RN-207 ainda não concluiu');
  j := pg_temp.agir(upro, j, 'devolver');
  perform pg_temp.passar(j, interval '10 seconds');
  perform private.vigiar_retornos();
  perform pg_temp.ok((select situacao = 'concluido' and concluido_em is not null from public.pedidos where id = p), 'RN-207 concluiu no fim');

  -- 11 e RLS: nomes iguais; cada um só vê o seu.
  p := pg_temp.servico(cli2, pro); perform pg_temp.sou(ucli2);
  j := public.pedir_retorno(p, 'Ficou mal feito', null, null, dois, false);
  perform pg_temp.ok(jsonb_array_length(public.ver_retornos()) = 1, 'só vê o seu');
  perform pg_temp.ok((select count(distinct e->>'pedido_id') = count(*) from jsonb_array_elements(pg_temp.ver(upro, j) || '[]'::jsonb) e) is not false, '11 por pedido');
  perform pg_temp.ok(pg_temp.erro(ucli, j, 'cancelar') = 'retorno_nao_encontrado', 'não age no dos outros');
  perform pg_temp.ok(not has_table_privilege('authenticated', 'public.retornos', 'select')
    and not has_table_privilege('authenticated', 'public.eventos_retorno', 'select')
    and not has_function_privilege('authenticated', 'private.vigiar_retornos()', 'execute'), 'RLS fechado');
  -- Horários inválidos: vazio, repetido, passado, 8º dia, período errado.
  for t in select * from unnest(array['[]',
      jsonb_build_array(dois->0, dois->0)::text,
      jsonb_build_array(jsonb_build_object('dia', hoje - 1, 'periodo', 'manha'))::text,
      jsonb_build_array(jsonb_build_object('dia', hoje + 7, 'periodo', 'manha'))::text,
      jsonb_build_array(jsonb_build_object('dia', hoje + 1, 'periodo', 'madrugada'))::text,
      '[{"dia": "ontem", "periodo": "manha"}]', 'null', '{}']) loop
    perform pg_temp.ok(pg_temp.erro(upro, j, 'mandar_horarios', jsonb_build_object('horarios', t::jsonb)) = 'horarios_invalidos', 'horário inválido ' || t);
  end loop;
  -- RN-235: suspenso.
  update public.pessoas set situacao = 'suspensa' where id = pro;
  k := pg_temp.ver(ucli2, j);
  perform pg_temp.ok(k->>'situacao' = 'devolvido' and k->>'fim' = 'suspenso', 'RN-235 suspenso');

  raise exception 'RESULTADO: tudo certo';
end $teste$;
