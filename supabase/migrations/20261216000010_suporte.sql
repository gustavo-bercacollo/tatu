-- 16/12/2026 (#225, RN-331 a RN-334): suporte de verdade, primeiro passo.
-- O assistente do app continua respondendo pela Ajuda; "Falar com uma
-- pessoa" (ou "Resolveu?" → Não) abre um caso que chega ao Painel do time.
-- A pessoa do Tatu responde pelo painel e a resposta volta para o app (com
-- aviso no celular). A IA de verdade e as decisões (D-01 a D-16) vêm depois.

create table public.casos_suporte (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  modo text not null check (modo in ('cliente', 'profissional')),
  assunto text not null,
  pedido text,
  -- RN-334: 1 urgente (15 min), 2 normal (2 h), 3 dúvida (1 dia útil).
  prioridade smallint not null default 2 check (prioridade between 0 and 3),
  situacao text not null default 'esperando'
    check (situacao in ('esperando', 'respondido', 'encerrado')),
  atendente text,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index casos_suporte_pessoa on public.casos_suporte (pessoa_id, criado_em desc);
create index casos_suporte_fila on public.casos_suporte (situacao, prioridade, criado_em);

create table public.mensagens_suporte (
  id bigint generated always as identity primary key,
  caso_id uuid not null references public.casos_suporte (id) on delete cascade,
  -- pessoa: quem pediu ajuda; time: a pessoa do Tatu; assistente: o que o
  -- assistente do app disse antes; nota: aviso no meio da conversa.
  de text not null check (de in ('pessoa', 'time', 'assistente', 'nota')),
  texto text not null check (length(texto) between 1 and 2000),
  autor text,
  criada_em timestamptz not null default now()
);
create index mensagens_suporte_caso on public.mensagens_suporte (caso_id, id);

alter table public.casos_suporte enable row level security;
alter table public.mensagens_suporte enable row level security;
revoke all on public.casos_suporte, public.mensagens_suporte from anon, authenticated;
-- Tudo passa pelas funções abaixo (security definer).

insert into public.configuracoes (chave, valor, sobre) values
  ('suporte_casos_dia', 5, 'RN-344: casos de suporte novos por pessoa por dia'),
  ('suporte_mensagens_minuto', 10, 'RN-344: mensagens ao suporte por minuto')
on conflict (chave) do nothing;

-- Prazo da primeira resposta (RN-334).
create function private.prazo_suporte(p_prioridade smallint, p_desde timestamptz)
returns timestamptz language sql immutable set search_path = '' as $$
  select p_desde + case p_prioridade
    when 0 then interval '5 minutes'
    when 1 then interval '15 minutes'
    when 2 then interval '2 hours'
    else interval '1 day' end
$$;

-- A conversa de um caso, para quem pediu ou para o time.
create function private.conversa_suporte(p_caso uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.id, 'de', m.de, 'texto', m.texto,
           'autor', case when m.de = 'time'
                         then split_part(coalesce(m.autor, 'Tatu'), ' ', 1) end,
           'em', m.criada_em) order by m.id), '[]'::jsonb)
    from public.mensagens_suporte m where m.caso_id = p_caso
$$;

-- App: o caso aberto deste modo (para continuar a conversa), ou nulo.
create function public.suporte_meu_caso(p_modo text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', c.id, 'situacao', c.situacao,
           'pedido', c.pedido, 'mensagens', private.conversa_suporte(c.id))
    from public.casos_suporte c
   where c.pessoa_id = private.minha_pessoa() and c.modo = p_modo
     and c.situacao <> 'encerrado'
   order by c.criado_em desc limit 1
$$;

-- App: "Falar com uma pessoa". Leva o que já foi conversado com o
-- assistente (RN-333: o suporte não pergunta de novo).
create function public.suporte_abrir(
  p_modo text, p_assunto text, p_pedido text, p_historico jsonb
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  caso uuid;
  m jsonb;
  prio smallint;
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if p_modo not in ('cliente', 'profissional') then raise exception 'dados_invalidos'; end if;
  select id into caso from public.casos_suporte
   where pessoa_id = eu and modo = p_modo and situacao <> 'encerrado'
   order by criado_em desc limit 1;
  if caso is not null then
    return public.suporte_meu_caso(p_modo);
  end if;
  if (select count(*) from public.casos_suporte
       where pessoa_id = eu and criado_em > now() - interval '1 day')
     >= private.config('suporte_casos_dia', 5) then
    raise exception 'limite';
  end if;
  -- RN-334: pedido ou cobrança é urgente; o resto é normal.
  prio := case when p_pedido is not null
                 or p_assunto ilike '%pagamento%' or p_assunto ilike '%cobran%'
               then 1 else 2 end;
  insert into public.casos_suporte (pessoa_id, modo, assunto, pedido, prioridade)
    values (eu, p_modo, left(coalesce(nullif(trim(p_assunto), ''), 'Outro'), 80),
            left(p_pedido, 200), prio)
    returning id into caso;
  for m in select * from jsonb_array_elements(coalesce(p_historico, '[]'::jsonb)) loop
    if (m ->> 'de') in ('pessoa', 'assistente') and length(trim(m ->> 'texto')) > 0 then
      insert into public.mensagens_suporte (caso_id, de, texto)
        values (caso, m ->> 'de', left(m ->> 'texto', 2000));
    end if;
  end loop;
  insert into public.mensagens_suporte (caso_id, de, texto)
    values (caso, 'nota', 'Chamamos uma pessoa do Tatu. Ela já recebe esta conversa.');
  return public.suporte_meu_caso(p_modo);
end $$;

-- App: mensagem da pessoa num caso aberto.
create function public.suporte_enviar(p_caso uuid, p_texto text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  c public.casos_suporte;
begin
  select * into c from public.casos_suporte where id = p_caso and pessoa_id = eu;
  if c.id is null then raise exception 'sem_acesso'; end if;
  if c.situacao = 'encerrado' then raise exception 'caso_encerrado'; end if;
  if length(trim(coalesce(p_texto, ''))) = 0 then raise exception 'dados_invalidos'; end if;
  if (select count(*) from public.mensagens_suporte m
       join public.casos_suporte k on k.id = m.caso_id
       where k.pessoa_id = eu and m.de = 'pessoa'
         and m.criada_em > now() - interval '1 minute')
     >= private.config('suporte_mensagens_minuto', 10) then
    raise exception 'limite';
  end if;
  insert into public.mensagens_suporte (caso_id, de, texto)
    values (p_caso, 'pessoa', left(trim(p_texto), 2000));
  update public.casos_suporte set situacao = 'esperando', atualizado_em = now()
   where id = p_caso;
  return private.conversa_suporte(p_caso);
end $$;

-- App: conversa atual (lida a cada poucos segundos com o chat aberto).
create function public.suporte_conversa(p_caso uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('situacao', c.situacao,
                            'mensagens', private.conversa_suporte(c.id))
    from public.casos_suporte c
   where c.id = p_caso and c.pessoa_id = private.minha_pessoa()
$$;

-- App: "Resolveu? Sim" encerra.
create function public.suporte_encerrar(p_caso uuid) returns void
language sql security definer set search_path = '' as $$
  update public.casos_suporte set situacao = 'encerrado', atualizado_em = now()
   where id = p_caso and pessoa_id = private.minha_pessoa()
$$;

revoke execute on function public.suporte_meu_caso(text),
  public.suporte_abrir(text, text, text, jsonb),
  public.suporte_enviar(uuid, text), public.suporte_conversa(uuid),
  public.suporte_encerrar(uuid) from public, anon;
grant execute on function public.suporte_meu_caso(text),
  public.suporte_abrir(text, text, text, jsonb),
  public.suporte_enviar(uuid, text), public.suporte_conversa(uuid),
  public.suporte_encerrar(uuid) to authenticated;

-- ===== Painel do time (só quem está em time_tatu) =====

create function public.painel_fila_suporte(p_aba text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select coalesce(jsonb_agg(x order by
             case when p_aba = 'encerrados' then 0 else x.prioridade end,
             x.desde desc), '[]'::jsonb)
    from (
      select c.id, p.nome, c.modo, c.assunto, c.prioridade, c.situacao,
             c.atualizado_em as desde,
             private.prazo_suporte(c.prioridade, c.criado_em) as prazo,
             (select left(m.texto, 120) from public.mensagens_suporte m
               where m.caso_id = c.id and m.de in ('pessoa', 'time')
               order by m.id desc limit 1) as ultima
        from public.casos_suporte c
        join public.pessoas p on p.id = c.pessoa_id
       where case p_aba
               when 'esperando' then c.situacao = 'esperando'
               when 'respondidos' then c.situacao = 'respondido'
               else c.situacao = 'encerrado' and c.atualizado_em > now() - interval '30 days'
             end
       limit 200) x);
end $$;

create function public.painel_caso_suporte(p_caso uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select jsonb_build_object(
           'id', c.id, 'nome', p.nome, 'cpf', private.cpf_mascarado(p.cpf),
           'modo', c.modo, 'assunto', c.assunto, 'pedido', c.pedido,
           'prioridade', c.prioridade, 'situacao', c.situacao,
           'entrou', c.criado_em,
           'prazo', private.prazo_suporte(c.prioridade, c.criado_em),
           'mensagens', private.conversa_suporte(c.id))
    from public.casos_suporte c join public.pessoas p on p.id = c.pessoa_id
   where c.id = p_caso);
end $$;

create function public.painel_responder_suporte(p_caso uuid, p_texto text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  quem text := lower(coalesce(auth.jwt() ->> 'email', ''));
  nome text;
  c public.casos_suporte;
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  select * into c from public.casos_suporte where id = p_caso;
  if c.id is null then raise exception 'sem_caso'; end if;
  if length(trim(coalesce(p_texto, ''))) = 0 then raise exception 'dados_invalidos'; end if;
  select coalesce(t.nome, 'Tatu') into nome from public.time_tatu t where lower(t.email) = quem;
  insert into public.mensagens_suporte (caso_id, de, texto, autor)
    values (p_caso, 'time', left(trim(p_texto), 2000), coalesce(nome, 'Tatu'));
  update public.casos_suporte set situacao = 'respondido', atendente = quem,
         atualizado_em = now() where id = p_caso;
  perform private.avisar(c.pessoa_id, c.modo, 'suporte', 'Suporte do Tatu',
    left(trim(p_texto), 200), jsonb_build_object('tela', 'suporte', 'caso', c.id));
  return public.painel_caso_suporte(p_caso);
end $$;

create function public.painel_encerrar_suporte(p_caso uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  insert into public.mensagens_suporte (caso_id, de, texto)
    values (p_caso, 'nota', 'Conversa encerrada. Precisando, é só escrever.');
  update public.casos_suporte set situacao = 'encerrado', atualizado_em = now()
   where id = p_caso;
end $$;

revoke execute on function public.painel_fila_suporte(text),
  public.painel_caso_suporte(uuid), public.painel_responder_suporte(uuid, text),
  public.painel_encerrar_suporte(uuid) from public, anon;
grant execute on function public.painel_fila_suporte(text),
  public.painel_caso_suporte(uuid), public.painel_responder_suporte(uuid, text),
  public.painel_encerrar_suporte(uuid) to authenticated;

-- Caso novo: e-mail ao time (o mesmo avisar-time da Revisão).
create function private.avisar_time_suporte() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
    body := jsonb_build_object('suporte_caso', new.id, 'assunto', new.assunto,
                               'prioridade', new.prioridade, 'pessoa_id', new.pessoa_id),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
  return new;
end $$;
create trigger avisar_time_suporte after insert on public.casos_suporte
  for each row execute function private.avisar_time_suporte();
