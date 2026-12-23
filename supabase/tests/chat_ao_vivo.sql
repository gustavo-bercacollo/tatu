-- Teste da migração 20261222000008. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  cli uuid; pro uuid; est uuid; d uuid; v uuid;
  uc uuid := gen_random_uuid(); up uuid := gen_random_uuid(); ue uuid := gen_random_uuid();
  ch uuid := gen_random_uuid(); em timestamptz; em2 timestamptz; j jsonb; n integer;
  t0 timestamptz := now() - interval '1 hour';
begin
  insert into auth.users (id, email) values (uc, 'c@teste.invalid'), (up, 'p@teste.invalid'), (ue, 'e@teste.invalid');
  insert into public.pessoas (nome, genero, nascimento) values ('Ana', 'mulher', '1990-01-01') returning id into cli;
  insert into public.pessoas (nome, genero, nascimento) values ('Luiza', 'mulher', '1990-01-01') returning id into pro;
  insert into public.pessoas (nome, genero, nascimento) values ('Bia', 'mulher', '1990-01-01') returning id into est;
  insert into public.acessos (auth_id, pessoa_id) values (uc, cli), (up, pro), (ue, est)
    on conflict (auth_id) do update set pessoa_id = excluded.pessoa_id;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao)
    values (cli, pro, 'Vazamento', 'Encanador', 'negociando') returning id into d;
  select id into v from public.conversas where cliente_id = cli and profissional_id = pro;
  if v is null then
    insert into public.conversas (cliente_id, profissional_id) values (cli, pro) returning id into v;
  end if;

  -- A cliente manda: volta a hora gravada; a mesma chave devolve a mesma hora.
  perform set_config('request.jwt.claims', json_build_object('sub', uc, 'role', 'authenticated')::text, true);
  em := public.enviar_mensagem(d, 'Consegue vir hoje?', ch);
  select criada_em into em2 from public.mensagens where autor_id = cli and chave = ch;
  if em is null or em <> em2 then raise exception 'FALHOU: enviar não devolveu a hora gravada'; end if;
  update public.mensagens set criada_em = t0 where autor_id = cli and chave = ch;
  if public.enviar_mensagem(d, 'Consegue vir hoje?', ch) <> t0 then
    raise exception 'FALHOU: a mesma chave não devolveu a mesma hora'; end if;
  select count(*) into n from public.mensagens where conversa_id = v;
  if n <> 1 then raise exception 'FALHOU: a mesma chave gravou de novo'; end if;
  if public.conversa_do_pedido(d, null)->>'outro_recebida_ate' is not null then
    raise exception 'FALHOU: chegou antes de chegar'; end if;
  if public.conversa_do_pedido(d, null)->>'conversa' <> v::text then
    raise exception 'FALHOU: sem o número da conversa'; end if;

  -- A profissional recebe: "chegou" não marca "lida".
  perform set_config('request.jwt.claims', json_build_object('sub', up, 'role', 'authenticated')::text, true);
  perform public.recebi_mensagens(jsonb_build_object(v, t0));
  if (public.minhas_conversas()->0->>'nao_lidas')::int <> 1 then
    raise exception 'FALHOU: chegou marcou como lida'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', uc, 'role', 'authenticated')::text, true);
  j := public.minhas_conversas()->0;
  if (j->>'outro_recebida_ate')::timestamptz <> t0 or j->>'outro_lida_ate' is not null then
    raise exception 'FALHOU: a cliente não vê que chegou: %', j; end if;

  -- No app cada envio é uma transação; aqui é uma só: a chave não passa adiante.
  perform set_config('tatu.chave', '', true);
  -- Leu até t0; a mensagem que chegou depois continua não lida.
  insert into public.mensagens (conversa_id, autor_id, pedido_id, texto, criada_em)
    values (v, cli, d, 'Estou em casa até 18h.', t0 + interval '1 minute');
  perform set_config('request.jwt.claims', json_build_object('sub', up, 'role', 'authenticated')::text, true);
  perform public.ler_conversa(v, t0);
  if (public.minhas_conversas()->0->>'nao_lidas')::int <> 1 then
    raise exception 'FALHOU: mensagem não vista virou lida'; end if;

  -- Não anda para trás nem passa de agora.
  perform public.ler_conversa(v, t0 - interval '1 day');
  perform public.recebi_mensagens(jsonb_build_object(v, t0 - interval '1 day'));
  if private.lida_ate(v, pro) <> t0 or private.recebida_ate(v, pro) <> t0 then
    raise exception 'FALHOU: a hora andou para trás'; end if;
  perform public.recebi_mensagens(jsonb_build_object(v, now() + interval '1 day'));
  if private.recebida_ate(v, pro) <> now() or private.lida_ate(v, pro) <> t0 then
    raise exception 'FALHOU: aceitou hora do futuro'; end if;
  -- Entrada estranha não derruba.
  perform public.recebi_mensagens('[]'::jsonb);
  perform public.recebi_mensagens('{"nada": "2026-12-22T10:00:00Z"}'::jsonb);

  perform set_config('tatu.chave', '', true);
  -- APK antigo: ler sem a hora lê tudo; enviar sem chave funciona.
  perform public.ler_conversa(p_conversa => v);
  if (public.minhas_conversas()->0->>'nao_lidas')::int <> 0 then
    raise exception 'FALHOU: APK antigo não marca como lida'; end if;
  perform public.enviar_mensagem(p_pedido => d, p_texto => 'Consigo.');
  if public.enviar_foto(d, d || '/foto.jpg', gen_random_uuid()) is null then
    raise exception 'FALHOU: foto sem a hora'; end if;

  -- As consultas continuam trazendo o que já traziam (foto, novo valor…).
  j := public.minhas_conversas()->0;
  if not (j ? 'novo_valor' and j->'pedido' ? 'pelo_chat' and j->'pedido' ? 'cancelado_por')
     or not (j->'mensagens') @> jsonb_build_array(jsonb_build_object('anexo', d || '/foto.jpg')) then
    raise exception 'FALHOU: minhas_conversas perdeu campos'; end if;

  -- O canal: só os dois.
  if not private.sou_do_canal('conversa:' || v) then raise exception 'FALHOU: a profissional não entra'; end if;
  if private.sou_do_canal('conversa:') or private.sou_do_canal('conversa:abc') or private.sou_do_canal(null)
     or private.sou_do_canal('x' || v) or private.sou_do_canal('conversa:' || v || ' ') then
    raise exception 'FALHOU: nome de canal errado aceito'; end if;

  -- Pelas regras do canal, como o app (papel `authenticated`).
  perform set_config('realtime.topic', 'conversa:' || v, true);
  set local role authenticated;
  insert into realtime.messages (topic, extension, event, payload, private)
    values ('conversa:' || v, 'broadcast', 'digitando', '{}', true);
  select count(*) into n from realtime.messages where topic = 'conversa:' || v;
  if n = 0 then raise exception 'FALHOU: quem é da conversa não ouve'; end if;

  perform set_config('request.jwt.claims', json_build_object('sub', ue, 'role', 'authenticated')::text, true);
  select count(*) into n from realtime.messages where topic = 'conversa:' || v;
  if n <> 0 then raise exception 'FALHOU: estranha ouve o canal'; end if;
  begin
    insert into realtime.messages (topic, extension, event, payload, private)
      values ('conversa:' || v, 'broadcast', 'digitando', '{}', true);
    raise exception 'FALHOU: estranha manda no canal';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.ler_conversa(v);
    raise exception 'FALHOU: estranha marca como lida';
  exception when raise_exception then
    if sqlerrm <> 'conversa_nao_encontrada' then raise; end if;
  end;
  perform public.recebi_mensagens(jsonb_build_object(v, now()));
  reset role;
  if exists (select 1 from public.leituras_conversa where pessoa_id = est) then
    raise exception 'FALHOU: estranha marcou que chegou'; end if;

  -- O aviso ao vivo saiu e nunca leva o texto.
  select count(*) into n from realtime.messages where topic = 'conversa:' || v and event = 'novidade';
  if n < 4 then raise exception 'FALHOU: faltou aviso ao vivo (%)', n; end if;
  if exists (select 1 from realtime.messages where topic = 'conversa:' || v and event = 'novidade'
             and (payload - 'id' - 'tipo') <> '{}'::jsonb) then
    raise exception 'FALHOU: o aviso leva mais que o tipo'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
