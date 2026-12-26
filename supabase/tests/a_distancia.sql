-- Testes do serviço à distância (#146). Rodar DEPOIS da migração
-- 20261226000002: termina com erro de propósito, então nada fica gravado.
create function pg_temp.sou(u uuid, mail text default 'x@exemplo.com') returns void
language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', u, 'role', 'authenticated', 'email', mail)::text, true)
$$;
-- Roda o comando e devolve o código do erro ('' = passou).
create function pg_temp.erro(cmd text) returns text language plpgsql as $$
begin
  execute cmd;
  return '';
exception when others then
  return sqlerrm;
end $$;
-- Pedido em negociação, com a conversa.
create function pg_temp.novo(c uuid, p uuid, m text default 'distancia') returns uuid
language plpgsql as $$
declare x uuid;
begin
  perform set_config('tatu.chave', '', true); -- cada pedido é um envio
  insert into public.conversas (cliente_id, profissional_id) values (c, p)
    on conflict do nothing;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, aceito_em)
    values (c, p, 'Uma logo', 'Designer', m, 'negociando', now()) returning id into x;
  return x;
end $$;
-- Valor enviado e confirmado.
create function pg_temp.fechado(uc uuid, up uuid, c uuid, p uuid, sinal int)
returns uuid language plpgsql as $$
declare x uuid := pg_temp.novo(c, p);
begin
  perform pg_temp.sou(up);
  perform public.enviar_valor(x, 0, 25000, gen_random_uuid(), sinal);
  perform pg_temp.sou(uc);
  perform public.confirmar_valor(x);
  return x;
end $$;
create function pg_temp.arquivo(x uuid, u uuid, nome text, mime text default 'image/png')
returns text language sql as $$
  insert into storage.objects (bucket_id, name, owner_id, metadata)
    values ('entregas', x || '/' || nome, u::text,
            jsonb_build_object('size', 1000, 'mimetype', mime))
  returning name
$$;

do $$
declare
  r text := '';
  uc uuid := gen_random_uuid(); up uuid := gen_random_uuid(); uo uuid := gen_random_uuid();
  cli uuid; pro uuid; ped uuid; loc uuid; j jsonb; ent uuid; ent2 uuid; k uuid; f text; e text;
  sit text; i int; c record;
begin
  insert into auth.users (id, email) values (uc, 'cli-dist@exemplo.com'),
    (up, 'pro-dist@exemplo.com'), (uo, 'outro-dist@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = uc;
  select pessoa_id into pro from public.acessos where auth_id = up;
  update public.pessoas set nome = 'Ana Teste', situacao = 'ativa' where id = cli;
  update public.pessoas set nome = 'Marina Teste', situacao = 'ativa' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.time_tatu (email, nome) values ('time-dist@exemplo.com', 'Time');

  -- Muitos pedidos no mesmo teste: os limites do dia não são o assunto aqui.
  insert into public.configuracoes (chave, valor) values
    ('limite_pedidos_abertos', 1000),
    ('limite_pedidos_hora', 1000)
    on conflict (chave) do update set valor = 1000;

  -- RN-95/RN-102: sem visita e sinal até 30%.
  ped := pg_temp.novo(cli, pro);
  perform pg_temp.sou(up);
  e := pg_temp.erro(format('select public.enviar_valor(%L, 100, 25000, null, 0)', ped));
  if e <> 'valor_invalido' then r := r || 'visita: ' || e || '; '; end if;
  e := pg_temp.erro(format('select public.enviar_valor(%L, 0, 25000, null, 7501)', ped));
  if e <> 'sinal_invalido' then r := r || 'sinal alto: ' || e || '; '; end if;
  -- App antigo, sem o sinal: continua funcionando.
  perform public.enviar_valor(p_pedido => ped, p_visita_centavos => 0,
    p_servico_centavos => 30000, p_chave => gen_random_uuid());
  perform public.enviar_valor(ped, 0, 25000, gen_random_uuid(), 7500);
  -- O cliente pede menos: o sinal cabe em 30% do valor novo.
  perform pg_temp.sou(uc);
  perform public.pedir_outro_valor(ped, 20000);
  if (select sinal_centavos from public.propostas where pedido_id = ped
      and situacao = 'pendente') <> 6000 then r := r || 'sinal da contraproposta; '; end if;
  perform pg_temp.sou(up);
  perform public.confirmar_valor(ped);
  j := private.distancia_json(ped);
  if j->>'situacao' <> 'em_servico' or j->>'sinal_situacao' <> 'guardado'
     or (j->>'sinal_centavos')::int <> 6000 then r := r || 'começo: ' || j || '; '; end if;

  -- No local nada mudou: valor confirmado, com código, e sem sinal.
  loc := pg_temp.novo(cli, pro, 'local');
  e := pg_temp.erro(format('select public.enviar_valor(%L, 0, 9000, null, 100)', loc));
  if e <> 'sinal_invalido' then r := r || 'sinal no local: ' || e || '; '; end if;
  perform public.enviar_valor(loc, 1000, 9000, gen_random_uuid());
  perform pg_temp.sou(uc);
  perform public.confirmar_valor(loc);
  if not exists (select 1 from public.pedidos where id = loc
      and situacao = 'valor_confirmado' and codigo_porta is not null) then
    r := r || 'local mudou; '; end if;

  -- #451/#452: a forma de pagamento volta só para o cliente; a hora do
  -- valor, para os dois. App antigo (sem p_pix): não sabemos.
  -- (a lista mostra o último pedido; aqui todos nascem no mesmo instante)
  update public.pedidos set criado_em = now() + interval '1 second' where id = loc;
  j := public.minhas_conversas() -> 0 -> 'pedido';
  if j->>'id' <> loc::text or j->>'pix' is not null or j->>'valor_em' is null then
    r := r || 'forma do app antigo: ' || j || '; '; end if;
  loc := pg_temp.novo(cli, pro);
  update public.pedidos set criado_em = now() + interval '2 seconds' where id = loc;
  perform pg_temp.sou(up);
  perform public.enviar_valor(loc, 0, 25000, gen_random_uuid(), 7500);
  perform pg_temp.sou(uc);
  perform public.confirmar_valor(loc, true);
  if (select x->'pedido'->>'pix' from jsonb_array_elements(public.minhas_conversas()) x
      where x->'pedido'->>'id' = loc::text) is distinct from 'true' then
    r := r || 'pix do cliente; '; end if;
  j := public.conversa_do_pedido(loc, null);
  if j->'propostas'->0->>'criada_em' is null or j::text like '%"pix"%' then
    r := r || 'hora do valor; '; end if;
  perform pg_temp.sou(up);
  if (select x->'pedido'->>'pix' from jsonb_array_elements(public.minhas_conversas()) x
      where x->'pedido'->>'id' = loc::text) is not null then
    r := r || 'pix para o profissional; '; end if;
  if has_table_privilege('authenticated', 'private.forma_do_valor', 'select') then
    r := r || 'forma aberta; '; end if;
  if has_function_privilege('anon', 'public.confirmar_valor(uuid, boolean)', 'execute') then
    r := r || 'confirmar sem conta; '; end if;
  update public.pedidos set criado_em = now() where criado_em > now();

  -- #453 · RN-181: novo valor pelo chat também começa o trabalho.
  update public.pedidos set situacao = 'concluido', concluido_em = now(),
    criado_em = now() + interval '3 seconds' where id = loc;
  perform public.enviar_novo_valor(loc, 'Outra logo', 0, 9000, gen_random_uuid());
  perform pg_temp.sou(uc);
  perform set_config('tatu.chave', '', true);
  ent := public.confirmar_novo_valor((select id from public.novos_valores
    where pedido_anterior_id = loc));
  if private.distancia_json(ent)->>'situacao' is distinct from 'em_servico' then
    r := r || 'novo valor à distância; '; end if;
  update public.pedidos set criado_em = now() where criado_em > now();
  ent := null;

  -- Prévia: o cliente vê por 24 h; arquivo que não chegou não vale.
  perform pg_temp.sou(up);
  e := pg_temp.erro(format('select public.enviar_entrega(%L, ''previa'', %L, ''a'', null)',
    ped, ped || '/nao-existe.png'));
  if e <> 'arquivo_invalido' then r := r || 'sem arquivo: ' || e || '; '; end if;
  f := pg_temp.arquivo(ped, up, 'p1.png');
  perform pg_temp.sou(uc);
  if private.vejo_entrega(f) then r := r || 'viu antes de enviar; '; end if;
  if private.envio_de_entrega(f) then r := r || 'cliente envia; '; end if;
  perform pg_temp.sou(up);
  perform public.enviar_entrega(ped, 'previa', f, 'p1.png', gen_random_uuid());
  perform pg_temp.sou(uc);
  if not private.vejo_entrega(f) then r := r || 'não viu a prévia; '; end if;
  update public.entregas_distancia set enviada_em = now() - interval '25 hours'
    where caminho = f;
  if private.vejo_entrega(f) then r := r || 'prévia não expirou; '; end if;
  perform pg_temp.sou(uo);
  if coalesce(private.vejo_entrega(f), false) then r := r || 'estranho viu; '; end if;
  if (private.distancia_json(ped))->>'sinal_situacao' <> 'guardado' then
    r := r || 'prévia liberou o sinal; '; end if;

  -- 1ª entrega (tocada duas vezes): uma só; libera o sinal.
  perform pg_temp.sou(up);
  f := pg_temp.arquivo(ped, up, 'e1.pdf', 'application/pdf'); k := gen_random_uuid();
  perform public.enviar_entrega(ped, 'entrega', f, 'e1.pdf', k);
  j := public.enviar_entrega(ped, 'entrega', f, 'e1.pdf', k);
  select id into ent from public.entregas_distancia where caminho = f;
  if j->>'sinal_situacao' <> 'liberado' or j->>'situacao' <> 'aguardando_confirmacao'
     or jsonb_array_length(j->'arquivos') <> 2 then r := r || 'entrega 1: ' || j || '; '; end if;
  -- O profissional não aprova a própria entrega, nem o caminho do no local.
  e := pg_temp.erro(format('select public.responder_entrega(%L, %L, ''aprovar'')', ped, ent));
  if e <> 'pedido_nao_encontrado' then r := r || 'pro aprovou: ' || e || '; '; end if;
  perform pg_temp.sou(uc);
  e := pg_temp.erro(format('select public.confirmar_conclusao(%L)', ped));
  if e <> 'etapa_invalida' then r := r || 'conclusão do local: ' || e || '; '; end if;
  -- As 2 horas do no local não aprovam a entrega.
  update public.pedidos set profissional_concluiu_em = now() - interval '3 hours' where id = ped;
  perform private.confirmar_sozinho(); perform private.vigiar_distancia();
  select situacao into sit from public.pedidos where id = ped;
  if sit <> 'aguardando_confirmacao' then r := r || 'aprovou em 3 h: ' || sit || '; '; end if;
  e := pg_temp.erro(format('select public.responder_entrega(%L, %L, ''reembolso'', ''x'')', ped, ent));
  if e <> 'reembolso_invalido' then r := r || 'reembolso na 1ª: ' || e || '; '; end if;
  j := public.responder_entrega(ped, ent, 'ajuste', 'Letras maiores');
  if j->>'situacao' <> 'em_servico' or j->>'ajuste' <> 'Letras maiores' then
    r := r || 'ajuste: ' || j || '; '; end if;

  -- 2ª entrega: aprovar a antiga não vale; reembolso trava a aprovação sozinha.
  perform pg_temp.sou(up);
  f := pg_temp.arquivo(ped, up, 'e2.pdf', 'application/pdf');
  perform public.enviar_entrega(ped, 'entrega', f, 'e2.pdf', gen_random_uuid());
  select id into ent2 from public.entregas_distancia where caminho = f;
  perform pg_temp.sou(uc);
  e := pg_temp.erro(format('select public.responder_entrega(%L, %L, ''aprovar'')', ped, ent));
  if e <> 'etapa_invalida' then r := r || 'aprovou a antiga: ' || e || '; '; end if;
  e := pg_temp.erro(format('select public.responder_entrega(%L, %L, ''ajuste'', ''x'')', ped, ent2));
  if e <> 'ajuste_invalido' then r := r || 'ajuste na 2ª: ' || e || '; '; end if;
  perform public.responder_entrega(ped, ent2, 'reembolso', 'Qualidade ruim');
  update public.pedidos set profissional_concluiu_em = now() - interval '49 hours' where id = ped;
  perform private.vigiar_distancia();
  select situacao into sit from public.pedidos where id = ped;
  if sit <> 'aguardando_confirmacao' then r := r || 'reembolso não travou: ' || sit || '; '; end if;
  e := pg_temp.erro('select public.painel_distancia()');
  if e <> 'sem_acesso' then r := r || 'painel aberto: ' || e || '; '; end if;
  perform pg_temp.sou(uo, 'time-dist@exemplo.com');
  if not private.vejo_entrega(f) then r := r || 'time não vê; '; end if;
  if jsonb_array_length(public.painel_distancia()) <> 1 then r := r || 'fila; '; end if;
  e := pg_temp.erro(format('select public.painel_decidir_distancia(%L, ''parte'', 14000)', ped));
  if e <> 'decisao_invalida' then r := r || 'parte = tudo: ' || e || '; '; end if;
  perform public.painel_decidir_distancia(ped, 'parte', 5000);
  if not exists (select 1 from public.trabalhos_distancia t join public.pedidos d on d.id = t.pedido_id
      where d.id = ped and d.situacao = 'concluido' and t.devolvido_centavos = 5000
        and t.sinal_situacao = 'liberado') then r := r || 'decisão; '; end if;
  if private.vejo_entrega(f) then r := r || 'time vê depois; '; end if;
  -- RN-249: sem entrega aprovada, a nota não conta.
  perform pg_temp.sou(uc);
  perform public.avaliar(ped, 1, null, null);
  if (select conta_na_nota from public.avaliacoes where pedido_id = ped) then
    r := r || 'nota contou; '; end if;

  -- Aprovada pelo cliente e aprovada sozinha em 48 h.
  for i in 1..2 loop
    ped := pg_temp.fechado(uc, up, cli, pro, 0);
    perform pg_temp.sou(up);
    f := pg_temp.arquivo(ped, up, 'a.png');
    perform public.enviar_entrega(ped, 'entrega', f, 'a.png', gen_random_uuid());
    select id into ent from public.entregas_distancia where caminho = f;
    perform pg_temp.sou(uc);
    if i = 1 then
      perform public.responder_entrega(ped, ent, 'aprovar');
      perform public.responder_entrega(ped, ent, 'aprovar'); -- toque duplo
    else
      update public.pedidos set profissional_concluiu_em = now() - interval '49 hours' where id = ped;
      perform private.vigiar_distancia();
    end if;
    select situacao into sit from public.pedidos where id = ped;
    if sit <> 'concluido' then r := r || 'aprovar ' || i || ': ' || sit || '; '; end if;
    perform public.avaliar(ped, 5, null, null);
    if not (select conta_na_nota from public.avaliacoes where pedido_id = ped) then
      r := r || 'nota não contou; '; end if;
  end loop;

  -- RN-105/RN-106: sinal de volta só depois do prazo; o 3º pausa.
  for i in 1..3 loop
    ped := pg_temp.fechado(uc, up, cli, pro, 5000);
    if i = 1 then
      e := pg_temp.erro(format('select public.pedir_sinal_de_volta(%L)', ped));
      if e <> 'etapa_invalida' then r := r || 'sinal antes do prazo: ' || e || '; '; end if;
    end if;
    update public.trabalhos_distancia set prazo_em = now() - interval '1 minute' where pedido_id = ped;
    perform public.pedir_sinal_de_volta(ped);
    perform pg_temp.sou(up);
    f := pg_temp.arquivo(ped, up, 'tarde.png');
    e := pg_temp.erro(format('select public.enviar_entrega(%L, ''entrega'', %L, ''t'', null)', ped, f));
    if e <> 'etapa_invalida' then r := r || 'entregou na análise: ' || e || '; '; end if;
    perform pg_temp.sou(uo, 'time-dist@exemplo.com');
    perform public.painel_decidir_distancia(ped, 'sinal_volta');
    select situacao into sit from public.pessoas where id = pro;
    if sit <> (case when i < 3 then 'ativa' else 'pausada' end) then
      r := r || 'pausa ' || i || ': ' || sit || '; '; end if;
  end loop;
  if (private.distancia_json(ped))->>'sinal_situacao' <> 'devolvido' then
    r := r || 'não devolveu; '; end if;

  -- Cancelar (RN-103), regra por regra. O tempo anda para trás em `antes`.
  update public.pessoas set situacao = 'ativa' where id = pro;
  for c in select * from (values
    -- nome, sinal, minutos desde confirmar, prévia há (min), mensagem há (min), entrega, volta?
    ('9 min, sem prévia',            5000,    9, null::int, null::int, false, true),
    ('11 min, sem prévia',           5000,   11, null,      null,      false, false),
    ('5 min, com prévia',            5000,    5, 2,         null,      false, false),
    ('23 h calado',                  5000, 1380, null,      null,      false, false),
    ('25 h calado',                  5000, 1500, null,      null,      false, true),
    ('mensagem há 23 h',             5000, 3000, null,      1380,      false, false),
    ('mensagem há 25 h',             5000, 3000, null,      1500,      false, true),
    ('prévia há 23 h',               5000, 3000, 1380,      null,      false, false),
    ('prévia há 25 h',               5000, 3000, 1500,      null,      false, true),
    ('5 dias, com prévia',           5000, 7200, 60,        null,      false, false),
    ('sem sinal, 5 dias',               0, 7200, 60,        60,        false, true),
    ('já entregou',                  5000,    5, null,      null,      true,  null),
    ('já entregou, sem sinal',          0,    5, null,      null,      true,  null)
  ) v(nome, sinal, antes, previa, mensagem, entrega, volta) loop
    delete from public.mensagens where conversa_id =
      (select id from public.conversas where cliente_id = cli and profissional_id = pro);
    ped := pg_temp.fechado(uc, up, cli, pro, c.sinal);
    perform pg_temp.sou(up);
    if c.previa is not null then
      perform public.enviar_entrega(ped, 'previa', pg_temp.arquivo(ped, up, 'p.png'), 'p.png', gen_random_uuid());
      update public.entregas_distancia set enviada_em = now() - make_interval(mins => c.previa) where pedido_id = ped;
    end if;
    if c.mensagem is not null then
      perform public.enviar_mensagem(ped, 'Oi');
      update public.mensagens set criada_em = now() - make_interval(mins => c.mensagem) where pedido_id = ped;
    end if;
    if c.entrega then
      perform public.enviar_entrega(ped, 'entrega', pg_temp.arquivo(ped, up, 'e.png'), 'e.png', gen_random_uuid());
    end if;
    update public.pedidos set valor_confirmado_em = now() - make_interval(mins => c.antes) where id = ped;
    e := pg_temp.erro(format('select public.cancelar_distancia(%L, true)', ped));
    if e <> 'pedido_nao_encontrado' then r := r || 'pro cancelou como cliente: ' || e || '; '; end if;
    perform pg_temp.sou(uc);
    j := private.distancia_json(ped) -> 'cancelar';
    if c.volta is null then
      e := pg_temp.erro(format('select public.cancelar_distancia(%L, false)', ped));
      if e <> 'etapa_invalida' or j <> 'null'::jsonb then r := r || c.nome || ': ' || e || '; '; end if;
      -- Também não depois de pedir ajuste.
      select id into ent from public.entregas_distancia where pedido_id = ped;
      perform public.responder_entrega(ped, ent, 'ajuste', 'x');
      e := pg_temp.erro(format('select public.cancelar_distancia(%L, false)', ped));
      if e <> 'etapa_invalida' then r := r || c.nome || ' (ajuste): ' || e || '; '; end if;
      continue;
    end if;
    if (j->>'sinal_volta')::boolean is distinct from c.volta then
      r := r || c.nome || ' mostra errado: ' || j || '; '; end if;
    if not c.volta then
      -- A tela dizia que voltava: não cancela por baixo do pano.
      e := pg_temp.erro(format('select public.cancelar_distancia(%L, true)', ped));
      if e <> 'sinal_mudou' then r := r || c.nome || ' piorou calado: ' || e || '; '; end if;
    end if;
    perform public.cancelar_distancia(ped, c.volta, 'outro');
    j := public.cancelar_distancia(ped, c.volta); -- toque duplo
    if j->>'situacao' <> 'cancelado' or j->>'sinal_situacao' <> (case when c.sinal = 0
         then 'sem_sinal' when c.volta then 'devolvido' else 'liberado' end)
       or j->'cancelar' <> 'null'::jsonb then r := r || c.nome || ': ' || j || '; '; end if;
    select (x->>'sinal_pago_centavos')::int into i
      from jsonb_array_elements(public.meus_pedidos_concluidos()) x where x->>'id' = ped::text;
    if i is distinct from (case when not c.volta then c.sinal end) then
      r := r || c.nome || ' na lista: ' || coalesce(i::text, 'nada') || '; '; end if;
  end loop;
  -- O profissional calado: um lembrete por silêncio, com 20 horas.
  update public.pessoas set genero = 'mulher' where id = cli;
  insert into public.aparelhos_push (pessoa_id, tipo, endpoint)
    values (pro, 'fcm', 'lembrete-teste');
  for c in select * from (values
    -- nome, sinal, confirmado há (min), mensagem há (min), prévia há (min), entrega, lembretes
    ('19 h calado',        5000, 1140, null::int, null::int, false, 0),
    ('20 h calado',        5000, 1201, null,      null,      false, 1),
    ('escreveu há 1 h',    5000, 3000, 60,        null,      false, 0),
    ('prévia há 1 h',      5000, 3000, null,      60,        false, 0),
    ('mensagem há 21 h',   5000, 3000, 1260,      null,      false, 1),
    ('já passou das 24 h', 5000, 1500, null,      null,      false, 0),
    ('sem sinal',             0, 1260, null,      null,      false, 0),
    ('já entregou',        5000, 1260, null,      null,      true,  0)
  ) v(nome, sinal, antes, mensagem, previa, entrega, quantos) loop
    delete from public.mensagens where conversa_id =
      (select id from public.conversas where cliente_id = cli and profissional_id = pro);
    ped := pg_temp.fechado(uc, up, cli, pro, c.sinal);
    perform pg_temp.sou(up);
    if c.mensagem is not null then
      perform public.enviar_mensagem(ped, 'Oi');
      update public.mensagens set criada_em = now() - make_interval(mins => c.mensagem) where pedido_id = ped;
    end if;
    if c.previa is not null or c.entrega then
      perform public.enviar_entrega(ped, case when c.entrega then 'entrega' else 'previa' end,
        pg_temp.arquivo(ped, up, 'l.png'), 'l.png', gen_random_uuid());
      update public.entregas_distancia set enviada_em = now()
        - make_interval(mins => coalesce(c.previa, 1260)) where pedido_id = ped;
    end if;
    update public.pedidos set valor_confirmado_em = now() - make_interval(mins => c.antes) where id = ped;
    delete from public.avisos_push where pessoa_id = pro;
    perform private.vigiar_distancia(); perform private.vigiar_distancia();
    select count(*) into i from public.avisos_push where pessoa_id = pro
      and dados->>'pedido' = ped::text and titulo like 'Dê notícias%';
    if i <> c.quantos then r := r || c.nome || ': ' || i || ' lembretes; '; end if;
    j := private.distancia_json(ped) -> 'lembrete';
    if (j <> 'null'::jsonb) <> (c.quantos = 1) then r := r || c.nome || ' no app: ' || j || '; '; end if;
    if c.nome = '20 h calado' then
      if not exists (select 1 from public.avisos_push where pessoa_id = pro
          and titulo = 'Dê notícias para a Ana'
          and corpo = 'Mande uma mensagem ou uma prévia em até 4 horas. Depois disso, se ela cancelar, o sinal volta para ela.'
          and dados->>'tela' = 'chat' and dados->>'modo' = 'profissional') then
        r := r || 'texto do lembrete: ' || j || '; '; end if;
      -- O cliente não vê o lembrete.
      perform pg_temp.sou(uc);
      if private.distancia_json(ped)->'lembrete' <> 'null'::jsonb then r := r || 'cliente viu; '; end if;
      -- Escreveu: zera. 19 h depois ainda não; 20 h depois, mais um.
      perform pg_temp.sou(up);
      perform public.enviar_mensagem(ped, 'Já te mando');
      update public.mensagens set criada_em = now() - interval '19 hours' where pedido_id = ped;
      perform private.vigiar_distancia();
      select count(*) into i from public.avisos_push where pessoa_id = pro and titulo like 'Dê notícias%';
      if i <> 1 or private.distancia_json(ped)->'lembrete' <> 'null'::jsonb then
        r := r || 'não zerou: ' || i || '; '; end if;
      -- Mais notícia (para trás no tempo): outro silêncio, 20 h completas.
      update public.pedidos set valor_confirmado_em = now() - interval '30 hours' where id = ped;
      update public.mensagens set criada_em = now() - interval '1210 minutes' where pedido_id = ped;
      perform private.vigiar_distancia(); perform private.vigiar_distancia();
      select count(*) into i from public.avisos_push where pessoa_id = pro and titulo like 'Dê notícias%';
      if i <> 2 then r := r || 'segundo silêncio: ' || i || '; '; end if;
    end if;
    update public.pedidos set situacao = 'cancelado', cancelado_em = now(), cancelado_por = 'tatu' where id = ped;
  end loop;
  -- As horas são configuráveis e o texto acompanha.
  insert into public.configuracoes (chave, valor) values ('lembrar_noticias_horas', 23)
    on conflict (chave) do update set valor = 23;
  delete from public.mensagens where conversa_id =
    (select id from public.conversas where cliente_id = cli and profissional_id = pro);
  ped := pg_temp.fechado(uc, up, cli, pro, 5000);
  update public.pedidos set valor_confirmado_em = now() - interval '23 hours' where id = ped;
  perform private.vigiar_distancia();
  if not exists (select 1 from public.avisos_push where pessoa_id = pro
      and dados->>'pedido' = ped::text and corpo like '%em até 1 hora. %') then
    r := r || 'horas do lembrete; '; end if;

  -- O que cada lado recebe nas listas.
  -- (no teste todos nascem na mesma hora: este é o mais novo)
  update public.pedidos set criado_em = now() + interval '1 second' where id = ped;
  perform pg_temp.sou(uc);
  select x->'pedido' into j from jsonb_array_elements(public.minhas_conversas()) x
    where x->'pedido'->>'id' = ped::text;
  if (j->'distancia'->>'servico_centavos')::int is distinct from 25000 or j->'distancia' ? 'agora' then
    r := r || 'lista de conversas: ' || coalesce(j::text, 'nada') || '; '; end if;
  perform public.cancelar_distancia(ped, false);
  perform pg_temp.sou(up);
  select x into j from jsonb_array_elements(public.meus_servicos()) x where x->>'id' = ped::text;
  if (j->>'sinal_pago_centavos')::int is distinct from 5000 then r := r || 'ganhos sem sinal; '; end if;

  -- Os prazos são configuráveis.
  insert into public.configuracoes (chave, valor) values ('cancelar_sinal_minutos', 60)
    on conflict (chave) do update set valor = 60;
  ped := pg_temp.fechado(uc, up, cli, pro, 5000);
  update public.pedidos set valor_confirmado_em = now() - interval '50 minutes' where id = ped;
  if not (private.cancelar_distancia_agora(ped)->>'sinal_volta')::boolean then
    r := r || 'prazo não configurável; '; end if;
  -- Passou o prazo e o sinal está com o suporte: cancelar não passa por cima.
  update public.trabalhos_distancia set prazo_em = now() - interval '1 minute' where pedido_id = ped;
  perform public.pedir_sinal_de_volta(ped);
  e := pg_temp.erro(format('select public.cancelar_distancia(%L, false)', ped));
  if e <> 'etapa_invalida' then r := r || 'cancelou na análise: ' || e || '; '; end if;

  -- RN-229: parada há 1 h, à distância continua e no local cai.
  ped := pg_temp.novo(cli, pro);
  loc := pg_temp.novo(cli, pro, 'local');
  update public.pedidos set aceito_em = now() - interval '1 hour',
      criado_em = now() - interval '1 hour' where id in (ped, loc);
  perform private.liberar_parados();
  if (select situacao from public.pedidos where id = ped) <> 'negociando'
     or (select situacao from public.pedidos where id = loc) <> 'cancelado' then
    r := r || 'conversa parada; '; end if;

  -- O chat dos dois lados.
  perform pg_temp.sou(uc);
  j := public.conversa_do_pedido(ped, null);
  if not j ? 'distancia' then r := r || 'chat sem distancia; '; end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
