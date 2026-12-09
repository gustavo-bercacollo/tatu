-- 09/12/2026 (issue #87): avisos no celular com o app fechado.
--
-- No app do Android (Play Store) o aviso vai pelo Firebase Cloud
-- Messaging; no navegador (link de teste), pelo Web Push. Cada evento
-- (novo chamado, alguém aceitou, valor, a caminho, mensagem...) entra na
-- fila `avisos_push`, respeitando as escolhas de notificação da pessoa
-- (`preferencias_notificacao`, issue #82). Na hora, o banco chama a Edge
-- Function `enviar-avisos` (pg_net), que manda a cada aparelho da pessoa.
-- O pg_cron chama de novo a cada minuto, caso uma chamada falhe.
-- O Firebase precisa do segredo FCM_CONTA_SERVICO na Edge Function (o
-- JSON da conta de serviço do projeto do Firebase).

create extension if not exists pg_net with schema extensions;

-- Um por aparelho em que a pessoa ativou os avisos. 'fcm': `endpoint` é
-- o token do Firebase. 'web': o endereço do navegador, com as chaves.
create table public.aparelhos_push (
  endpoint text primary key check (char_length(endpoint) <= 1000),
  tipo text not null check (tipo in ('fcm', 'web')),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  p256dh text check (char_length(p256dh) <= 200),
  auth text check (char_length(auth) <= 100),
  criado_em timestamptz not null default now(),
  check (tipo = 'fcm' or (endpoint ~ '^https://' and p256dh is not null
                          and auth is not null))
);
create index on public.aparelhos_push (pessoa_id);

-- A fila. `dados` diz o que abrir ao tocar: {"tela": "chamado", "pedido": ...}.
create table public.avisos_push (
  id bigint generated always as identity primary key,
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  titulo text not null,
  corpo text not null,
  dados jsonb not null default '{}'::jsonb,
  -- Aviso que perde o sentido logo (chamado: 45 s, RN-18) vence antes.
  vale_segundos integer not null default 86400,
  criado_em timestamptz not null default now(),
  enviado_em timestamptz
);
create index on public.avisos_push (criado_em) where enviado_em is null;

-- As chaves VAPID do Web Push. A Edge Function cria na primeira vez; a
-- privada nunca sai do servidor.
create table public.chaves_push (
  id smallint primary key default 1 check (id = 1),
  publica text not null,
  privada text not null,
  criada_em timestamptz not null default now()
);

-- Só pelas funções abaixo.
alter table public.aparelhos_push enable row level security;
alter table public.avisos_push enable row level security;
alter table public.chaves_push enable row level security;
revoke all on public.aparelhos_push, public.avisos_push, public.chaves_push
  from anon, authenticated;

-- ---------- App ----------

-- Guarda o aparelho da pessoa logada. Se o aparelho era de outra conta
-- (trocou de conta no mesmo navegador), passa para esta.
create function public.registrar_aparelho_push(
  p_tipo text,
  p_endpoint text,
  p_p256dh text default null,
  p_auth text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_tipo not in ('fcm', 'web') or coalesce(p_endpoint, '') = '' then
    raise exception 'aparelho_invalido';
  end if;
  insert into public.aparelhos_push (endpoint, tipo, pessoa_id, p256dh, auth)
    values (p_endpoint, p_tipo, eu, p_p256dh, p_auth)
  on conflict (endpoint) do update
    set tipo = excluded.tipo, pessoa_id = excluded.pessoa_id,
        p256dh = excluded.p256dh,
        auth = excluded.auth, criado_em = now();
end $$;

-- Ao sair da conta: o aparelho para de receber os avisos dela.
create function public.remover_aparelho_push(p_endpoint text) returns void
language sql security definer set search_path = '' as $$
  delete from public.aparelhos_push
  where endpoint = p_endpoint and pessoa_id = private.minha_pessoa()
$$;

-- A chave pública que o navegador (Web Push) usa para ativar os avisos (nula até a
-- Edge Function rodar a primeira vez).
create function public.chave_publica_push() returns text
language sql stable security definer set search_path = '' as $$
  select publica from public.chaves_push where id = 1
$$;

revoke all on function public.registrar_aparelho_push(text, text, text, text) from public, anon;
revoke all on function public.remover_aparelho_push(text) from public, anon;
revoke all on function public.chave_publica_push() from public;
grant execute on function public.registrar_aparelho_push(text, text, text, text) to authenticated;
grant execute on function public.remover_aparelho_push(text) to authenticated;
grant execute on function public.chave_publica_push() to anon, authenticated;

-- ---------- Edge Function (só a chave de serviço) ----------

create function public.chaves_push_servidor() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('publica', publica, 'privada', privada)
  from public.chaves_push where id = 1
$$;

-- Guarda as chaves criadas agora; se outra chamada criou antes, vale a
-- primeira (devolve a que ficou).
create function public.guardar_chaves_push(p_publica text, p_privada text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.chaves_push (id, publica, privada)
    values (1, p_publica, p_privada)
  on conflict (id) do nothing;
  return public.chaves_push_servidor();
end $$;

-- Os avisos ainda não enviados, com os aparelhos de cada pessoa. Marca
-- como enviados (cada aviso sai uma vez só). Aviso vencido não sai.
create function public.pegar_avisos_push() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  r jsonb;
begin
  with marcados as (
    update public.avisos_push set enviado_em = now()
    where enviado_em is null
    returning *
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', m.id,
      'titulo', m.titulo,
      'corpo', m.corpo,
      'dados', m.dados,
      'vale_segundos', greatest(m.vale_segundos
        - extract(epoch from now() - m.criado_em)::integer, 0),
      'aparelhos', (select coalesce(jsonb_agg(jsonb_build_object(
          'tipo', a.tipo, 'endpoint', a.endpoint, 'p256dh', a.p256dh,
          'auth', a.auth)), '[]'::jsonb)
        from public.aparelhos_push a where a.pessoa_id = m.pessoa_id)
    ) order by m.id), '[]'::jsonb)
    into r
  from marcados m
  where m.criado_em + make_interval(secs => m.vale_segundos) > now();
  return r;
end $$;

-- O serviço de push disse que o aparelho não existe mais (410/404).
create function public.aparelho_push_invalido(p_endpoint text) returns void
language sql security definer set search_path = '' as $$
  delete from public.aparelhos_push where endpoint = p_endpoint
$$;

revoke all on function public.chaves_push_servidor() from public, anon, authenticated;
revoke all on function public.guardar_chaves_push(text, text) from public, anon, authenticated;
revoke all on function public.pegar_avisos_push() from public, anon, authenticated;
revoke all on function public.aparelho_push_invalido(text) from public, anon, authenticated;
grant execute on function public.chaves_push_servidor() to service_role;
grant execute on function public.guardar_chaves_push(text, text) to service_role;
grant execute on function public.pegar_avisos_push() to service_role;
grant execute on function public.aparelho_push_invalido(text) to service_role;

-- ---------- Fila ----------

-- A pessoa quer este aviso? Sem escolha salva, vale o padrão do app
-- (os avisos de pedido e de chamado nascem ligados, issue #82).
create function private.quer_aviso(p uuid, p_modo text, p_tipo text)
returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select (n.dados -> 'avisos' -> p_tipo) is distinct from 'false'::jsonb
    from public.preferencias_notificacao n
    where n.pessoa_id = p and n.modo = p_modo), true)
$$;

-- Primeiro nome ("Ana"), ou o padrão.
create function private.primeiro_nome(p uuid, padrao text) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce(nullif(split_part(trim(coalesce(
    (select nome from public.pessoas where id = p), '')), ' ', 1), ''), padrao)
$$;

-- R$ 1.234,50
create function private.reais(centavos integer) returns text
language sql immutable set search_path = '' as $$
  select 'R$ ' || replace(to_char(centavos / 100, 'FM999,999,990'), ',', '.')
         || ',' || lpad((centavos % 100)::text, 2, '0')
$$;

-- Chama a Edge Function, que manda o que está na fila. O pg_net só faz
-- a chamada depois que a mudança foi gravada.
create function private.mandar_avisos() returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/enviar-avisos',
    body := '{}'::jsonb,
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 10000);
end $$;

-- Põe um aviso na fila (se a pessoa quer e tem aparelho com avisos).
create function private.avisar(
  p uuid,
  p_modo text,
  p_tipo text,
  p_titulo text,
  p_corpo text,
  p_dados jsonb,
  p_vale_segundos integer default 86400
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p is null or not private.quer_aviso(p, p_modo, p_tipo)
     or not exists (select 1 from public.aparelhos_push where pessoa_id = p) then
    return;
  end if;
  insert into public.avisos_push (pessoa_id, titulo, corpo, dados, vale_segundos)
    values (p, left(p_titulo, 120), left(coalesce(p_corpo, ''), 200),
            p_dados || jsonb_build_object('modo', p_modo), p_vale_segundos);
  perform private.mandar_avisos();
end $$;

revoke execute on function private.avisar(uuid, text, text, text, text, jsonb, integer) from public;
revoke execute on function private.mandar_avisos() from public;

-- ---------- Eventos ----------

-- RN-18: o pedido chegou a um profissional ("Novo chamado · Encanador ·
-- 1,2 km"). Vale 45 s, o tempo que o chamado fica na tela dele.
create function private.aviso_novo_chamado() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  select * into d from public.pedidos where id = new.pedido_id;
  perform private.avisar(new.profissional_id, 'profissional', 'novo',
    'Novo chamado · ' || d.profissao
      || case when new.distancia_km is not null
           then ' · ' || replace(new.distancia_km::text, '.', ',') || ' km'
           else '' end,
    coalesce(nullif(trim(d.descricao), ''), 'Toque para ver o chamado.'),
    jsonb_build_object('tela', 'chamado', 'pedido', d.id), 45);
  return null;
end $$;

create trigger aviso_novo_chamado after insert on public.chamados
  for each row when (new.situacao = 'enviado')
  execute function private.aviso_novo_chamado();

-- Mudanças do pedido que o outro lado precisa saber.
create function private.aviso_pedido() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  pro text := private.primeiro_nome(new.profissional_id, 'O profissional');
  cli text := private.primeiro_nome(new.cliente_id, 'O cliente');
  dados jsonb := jsonb_build_object('tela', 'pedido', 'pedido', new.id);
begin
  -- RN-20/RN-21: alguém aceitou (o cliente tem 3 minutos para escolher).
  if old.situacao = 'buscando' and new.situacao = 'aguardando_cliente' then
    perform private.avisar(new.cliente_id, 'cliente', 'aceitou',
      pro || ' aceitou seu pedido', 'Você tem 3 minutos para escolher.',
      dados, 180);
  -- RN-304: o cliente escolheu o profissional.
  elsif old.situacao = 'aguardando_cliente' and new.situacao = 'negociando' then
    perform private.avisar(new.profissional_id, 'profissional', 'novo',
      cli || ' escolheu você', 'Combinem os detalhes e o valor por aqui.',
      jsonb_build_object('tela', 'chat', 'pedido', new.id));
  -- RN-165: saiu e chegou.
  elsif new.situacao = 'a_caminho' and old.situacao <> 'a_caminho' then
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      pro || ' está a caminho', 'Acompanhe pelo app.', dados);
  elsif new.situacao = 'chegou' and old.situacao <> 'chegou' then
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      pro || ' chegou', 'Passe o código para começar o serviço.', dados);
  -- RN-172: o profissional concluiu; falta o cliente confirmar.
  elsif new.situacao = 'aguardando_confirmacao'
        and old.situacao <> 'aguardando_confirmacao' then
    perform private.avisar(new.cliente_id, 'cliente', 'pagamento',
      'Confirme o serviço de ' || pro, 'Toque para confirmar.', dados);
  end if;
  return null;
end $$;

create trigger aviso_pedido after update of situacao on public.pedidos
  for each row when (old.situacao is distinct from new.situacao)
  execute function private.aviso_pedido();

-- RN-26/RN-27: valor novo de um lado chega ao outro.
create function private.aviso_proposta() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  total integer := new.visita_centavos + new.servico_centavos;
  dados jsonb := jsonb_build_object('tela', 'chat', 'pedido', new.pedido_id);
begin
  select * into d from public.pedidos where id = new.pedido_id;
  if tg_op = 'INSERT' then
    if new.tipo in ('valor', 'novo_valor') then
      perform private.avisar(d.cliente_id, 'cliente', 'pagamento',
        private.primeiro_nome(d.profissional_id, 'O profissional')
          || ' enviou o valor',
        private.reais(total) || ' · Toque para ver.', dados);
    elsif new.tipo = 'contraproposta' then
      perform private.avisar(d.profissional_id, 'profissional', 'valor',
        private.primeiro_nome(d.cliente_id, 'O cliente') || ' pediu outro valor',
        private.reais(total) || ' · Toque para responder.', dados);
    end if;
  elsif new.situacao = 'confirmada' and old.situacao <> 'confirmada' then
    if new.tipo = 'contraproposta' then
      -- O profissional aceitou o valor que o cliente pediu.
      perform private.avisar(d.cliente_id, 'cliente', 'pagamento',
        private.primeiro_nome(d.profissional_id, 'O profissional')
          || ' aceitou o valor',
        private.reais(total) || ' · Valor confirmado.', dados);
    else
      perform private.avisar(d.profissional_id, 'profissional', 'valor',
        private.primeiro_nome(d.cliente_id, 'O cliente') || ' confirmou o valor',
        private.reais(total) || ' · Pode ir até o endereço.', dados);
    end if;
  end if;
  return null;
end $$;

create trigger aviso_proposta_nova after insert on public.propostas
  for each row execute function private.aviso_proposta();
create trigger aviso_proposta_confirmada after update of situacao on public.propostas
  for each row when (old.situacao is distinct from new.situacao)
  execute function private.aviso_proposta();

-- Mensagem nova no chat (RN-180: depois do serviço também, sempre como
-- mensagem, nunca como chamado).
create function private.aviso_mensagem() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  c public.conversas;
  para uuid;
begin
  if new.autor_id is null then
    return null;
  end if;
  select * into c from public.conversas where id = new.conversa_id;
  para := case when new.autor_id = c.cliente_id then c.profissional_id
               else c.cliente_id end;
  perform private.avisar(para,
    case when para = c.profissional_id then 'profissional' else 'cliente' end,
    case when para = c.profissional_id then 'respondeu' else 'mensagens' end,
    private.primeiro_nome(new.autor_id, 'Mensagem nova'),
    case when new.anexo is not null then 'Enviou uma foto.'
         else left(new.texto, 120) end,
    jsonb_build_object('tela', 'chat', 'pedido', new.pedido_id));
  return null;
end $$;

create trigger aviso_mensagem after insert on public.mensagens
  for each row execute function private.aviso_mensagem();

-- ---------- Rede de segurança ----------

-- A cada minuto: se ficou aviso na fila (a chamada falhou), chama de
-- novo; aviso com mais de 7 dias sai da fila.
create function private.revisar_avisos() returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.avisos_push where criado_em < now() - interval '7 days';
  if exists (select 1 from public.avisos_push
             where enviado_em is null
               and criado_em + make_interval(secs => vale_segundos) > now()) then
    perform private.mandar_avisos();
  end if;
end $$;

select cron.schedule('tatu-revisar-avisos', '* * * * *',
  'select private.revisar_avisos()');
