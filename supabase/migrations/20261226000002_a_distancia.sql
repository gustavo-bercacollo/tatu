-- #146 · Serviço à distância de verdade (RN-95, RN-96, RN-99 a RN-106,
-- RN-125 a RN-127): sinal no valor, prévias, entregas, ajuste, aprovação
-- (também sozinha), reembolso e sinal de volta. A cobrança continua
-- simulada (#89): aqui fica só em que ponto está cada parte do dinheiro.

-- ---------------------------------------------------------------------
-- Tabelas (o app só lê pelas funções)
-- ---------------------------------------------------------------------
alter table public.propostas
  add column sinal_centavos integer not null default 0
    check (sinal_centavos >= 0 and sinal_centavos <= servico_centavos); -- RN-102

create table public.trabalhos_distancia (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  conversa_id uuid not null references public.conversas (id) on delete cascade,
  prazo_em timestamptz not null,                                        -- RN-89
  sinal_centavos integer not null default 0 check (sinal_centavos >= 0),
  sinal_situacao text not null default 'sem_sinal' check (sinal_situacao in
    ('sem_sinal', 'guardado', 'liberado', 'em_analise', 'devolvido')),  -- RN-103
  ajuste text check (char_length(ajuste) between 1 and 1000),           -- RN-101
  reembolso_motivo text check (char_length(reembolso_motivo) between 1 and 300),
  em_analise_desde timestamptz,                                         -- RN-104
  decisao text check (decisao in ('tudo', 'parte', 'nada', 'sinal_volta', 'sinal_fica')),
  devolvido_centavos integer not null default 0 check (devolvido_centavos >= 0),
  decidido_por uuid,
  decidido_em timestamptz,
  lembrado_de timestamptz,   -- o silêncio (desde quando) que já teve lembrete
  lembrado_em timestamptz,
  mudou_em timestamptz not null default now()
);

create table public.entregas_distancia (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references public.pedidos (id) on delete cascade,
  conversa_id uuid not null references public.conversas (id) on delete cascade,
  tipo text not null check (tipo in ('previa', 'entrega')),
  numero smallint check (numero between 1 and 2),                       -- RN-101
  caminho text,
  link text,
  nome text not null check (char_length(nome) between 1 and 200),
  bytes bigint,
  chave uuid,
  enviada_em timestamptz not null default now(),
  check (num_nonnulls(caminho, link) = 1),
  check ((tipo = 'entrega') = (numero is not null)),
  unique (pedido_id, numero),
  unique (pedido_id, chave)
);
create unique index on public.entregas_distancia (caminho);

-- RN-106: conta para a pausa.
create table public.sinais_sem_entrega (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  em timestamptz not null default now()
);
create index on public.sinais_sem_entrega (profissional_id, em);

alter table public.trabalhos_distancia enable row level security;
alter table public.entregas_distancia enable row level security;
alter table public.sinais_sem_entrega enable row level security;
revoke all on public.trabalhos_distancia, public.entregas_distancia,
  public.sinais_sem_entrega from anon, authenticated;

create trigger ao_vivo after insert on public.entregas_distancia
  for each row execute function private.avisar_ao_vivo('proposta');
create trigger ao_vivo after insert or update on public.trabalhos_distancia
  for each row execute function private.avisar_ao_vivo('proposta');

-- ---------------------------------------------------------------------
-- O valor com sinal (RN-102)
-- ---------------------------------------------------------------------
drop function public.enviar_valor(uuid, integer, integer, uuid);
create function public.enviar_valor(
  p_pedido uuid,
  p_visita_centavos integer,
  p_servico_centavos integer,
  p_chave uuid default null,
  p_sinal_centavos integer default 0
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  modo_do_pedido text;
  sinal integer := coalesce(p_sinal_centavos, 0);
begin
  if p_chave is not null then
    if exists (select 1 from public.propostas
               where autor_id = private.minha_pessoa() and chave = p_chave) then
      return;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  if private.papel_no_pedido(p_pedido) is distinct from 'profissional' then
    raise exception 'pedido_nao_encontrado';
  end if;
  select modo into modo_do_pedido from public.pedidos where id = p_pedido;
  if modo_do_pedido = 'distancia' then
    -- RN-95: só o serviço, sem visita.
    if coalesce(p_visita_centavos, 0) > 0 or coalesce(p_servico_centavos, 0) <= 0 then
      raise exception 'valor_invalido';
    end if;
    if sinal < 0 or sinal::bigint * 100
       > p_servico_centavos::bigint * private.config('sinal_maximo_por_cento', 30) then
      raise exception 'sinal_invalido';
    end if;
  elsif sinal <> 0 then
    raise exception 'sinal_invalido';
  end if;
  perform private.enviar_valor_base(p_pedido, p_visita_centavos,
                                    p_servico_centavos);
  if sinal > 0 then
    update public.propostas set sinal_centavos = sinal
      where pedido_id = p_pedido and tipo = 'valor' and situacao = 'pendente';
  end if;
end $$;
revoke execute on function
  public.enviar_valor(uuid, integer, integer, uuid, integer) from public, anon;
grant execute on function
  public.enviar_valor(uuid, integer, integer, uuid, integer) to authenticated;

-- O cliente pediu outro valor: o sinal pedido continua, dentro do limite.
create function private.sinal_da_contraproposta() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.sinal_centavos := least(
    coalesce((select v.sinal_centavos from public.propostas v
              where v.pedido_id = new.pedido_id and v.tipo = 'valor'
              order by v.rodada desc limit 1), 0),
    (new.servico_centavos::bigint
       * private.config('sinal_maximo_por_cento', 30) / 100)::integer);
  return new;
end $$;
create trigger sinal_da_contraproposta before insert on public.propostas
  for each row when (new.tipo = 'contraproposta')
  execute function private.sinal_da_contraproposta();

-- RN-95/RN-103: confirmado o valor, o pedido à distância vai direto para Em
-- andamento e o sinal fica guardado.
create function private.comecar_a_distancia(p uuid, p_sinal integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.pedidos set situacao = 'em_servico', iniciado_em = now(),
      valor_confirmado_em = now()
    where id = p and modo = 'distancia' and situacao = 'negociando';
  if not found then
    raise exception 'valor_indisponivel';
  end if;
  insert into public.trabalhos_distancia (pedido_id, conversa_id, prazo_em,
      sinal_centavos, sinal_situacao)
    values (p, private.conversa_do_pedido(p),
      now() + make_interval(days => private.config('valor_aberto_dias', 7)),
      p_sinal, case when p_sinal > 0 then 'guardado' else 'sem_sinal' end);
end $$;

-- ---------------------------------------------------------------------
-- Arquivos: entregas/{pedido}/...
-- ---------------------------------------------------------------------
-- 50 MB é o máximo por arquivo no plano gratuito do Supabase (RN-125 fala
-- em 100 MB como exemplo). Zip, programa e link só entram quando houver
-- antivírus e verificação de link (RN-126).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('entregas', 'entregas', false, 52428800, array[
  'image/jpeg', 'image/png', 'image/webp', 'image/heic',
  'video/mp4', 'video/quicktime', 'application/pdf',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation'])
on conflict (id) do nothing;

create function private.envio_de_entrega(nome text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos d
      where d.id = private.pasta(nome) and d.modo = 'distancia'
        and d.situacao = 'em_servico'
        and d.profissional_id = private.minha_pessoa())
    and (select count(*) from storage.objects
         where bucket_id = 'entregas'
           and name like split_part(nome, '/', 1) || '/%')
        < private.config('limite_arquivos_entrega', 30)
$$;

-- Quem mandou sempre vê. O cliente só vê o que foi enviado de fato, e a
-- prévia só por 24 horas (RN-99). O time, só com caso em análise (RN-104).
create function private.vejo_entrega(p_nome text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case private.papel_no_pedido(private.pasta(p_nome))
    when 'profissional' then true
    when 'cliente' then exists (select 1 from public.entregas_distancia e
      where e.caminho = p_nome and (e.tipo = 'entrega' or e.enviada_em
        > now() - make_interval(hours => private.config('previa_horas', 24))))
    else private.sou_do_time() and exists (
      select 1 from public.trabalhos_distancia t
      where t.pedido_id = private.pasta(p_nome)
        and t.em_analise_desde is not null and t.decidido_em is null)
  end
$$;

create policy entregas_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'entregas' and private.envio_de_entrega(name));
create policy entregas_ver on storage.objects for select to authenticated
  using (bucket_id = 'entregas' and private.vejo_entrega(name));

-- ---------------------------------------------------------------------
-- O profissional manda prévia ou entrega
-- ---------------------------------------------------------------------
create function public.enviar_entrega(
  p_pedido uuid, p_tipo text, p_caminho text, p_nome text, p_chave uuid
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  t public.trabalhos_distancia;
  o record;
  n smallint;
begin
  d := private.meu_atendimento(p_pedido);
  if exists (select 1 from public.entregas_distancia
             where pedido_id = p_pedido and chave = p_chave) then
    return private.distancia_json(p_pedido); -- o mesmo toque de novo
  end if;
  select * into t from public.trabalhos_distancia
    where pedido_id = p_pedido for update;
  if t.pedido_id is null or d.situacao <> 'em_servico'
     or t.sinal_situacao = 'em_analise' then
    raise exception 'etapa_invalida';
  end if;
  if not private.posso_escrever(t.conversa_id, p_pedido) then
    raise exception 'chat_bloqueado';
  end if;
  if p_tipo is null or p_tipo not in ('previa', 'entrega') then
    raise exception 'entrega_invalida';
  end if;
  -- O arquivo tem que ter chegado de verdade, mandado por esta pessoa.
  select (x.metadata ->> 'size')::bigint as bytes, x.metadata ->> 'mimetype' as mime
    into o from storage.objects x
    where x.bucket_id = 'entregas' and x.name = p_caminho
      and x.owner_id = (select auth.uid())::text
      and split_part(p_caminho, '/', 1) = p_pedido::text;
  if not found or exists (select 1 from public.entregas_distancia
                          where caminho = p_caminho) then
    raise exception 'arquivo_invalido';
  end if;
  -- RN-127.
  if p_tipo = 'previa' and coalesce(o.mime, '')
     !~ '^(image/|video/|application/pdf$)' then
    raise exception 'previa_invalida';
  end if;
  if p_tipo = 'entrega' then
    select count(*) + 1 into n from public.entregas_distancia
      where pedido_id = p_pedido and tipo = 'entrega';
    if n > 2 then
      raise exception 'sem_entregas';                        -- RN-101
    end if;
  end if;
  insert into public.entregas_distancia (pedido_id, conversa_id, tipo, numero,
      caminho, nome, bytes, chave)
    values (p_pedido, t.conversa_id, p_tipo, n, p_caminho,
      left(coalesce(nullif(trim(p_nome), ''), 'arquivo'), 200), o.bytes, p_chave);
  if p_tipo = 'entrega' then
    update public.trabalhos_distancia set mudou_em = now(),
        -- RN-103: a 1ª entrega libera o sinal.
        sinal_situacao = case when sinal_situacao = 'guardado' then 'liberado'
                              else sinal_situacao end
      where pedido_id = p_pedido;
    update public.pedidos set situacao = 'aguardando_confirmacao',
        profissional_concluiu_em = now()
      where id = p_pedido;
  else
    perform private.avisar(d.cliente_id, 'cliente', 'mensagens',
      private.primeiro_nome(d.profissional_id, 'O profissional') || ' mandou uma prévia',
      'Ela fica disponível por ' || private.config('previa_horas', 24) || ' horas.',
      jsonb_build_object('tela', 'chat', 'pedido', p_pedido));
  end if;
  return private.distancia_json(p_pedido);
end $$;

-- ---------------------------------------------------------------------
-- O cliente responde (RN-100, RN-101, RN-104, RN-105)
-- ---------------------------------------------------------------------
create function public.responder_entrega(
  p_pedido uuid, p_entrega uuid, p_acao text, p_texto text default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  t public.trabalhos_distancia;
  e public.entregas_distancia;
  escrito text := nullif(trim(coalesce(p_texto, '')), '');
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.cliente_id is distinct from private.minha_pessoa() then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into t from public.trabalhos_distancia
    where pedido_id = p_pedido for update;
  select * into e from public.entregas_distancia
    where pedido_id = p_pedido and tipo = 'entrega' order by numero desc limit 1;
  -- Vale só para a última entrega: nunca aprova outra que chegou depois.
  if e.id is null or e.id is distinct from p_entrega then
    raise exception 'etapa_invalida';
  end if;
  if p_acao = 'aprovar' and d.situacao = 'concluido' then
    return private.distancia_json(p_pedido); -- tocou duas vezes
  end if;
  if d.situacao <> 'aguardando_confirmacao' or t.em_analise_desde is not null then
    raise exception 'etapa_invalida';
  end if;
  if p_acao = 'aprovar' then
    update public.pedidos set situacao = 'concluido', concluido_em = now()
      where id = p_pedido;
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(d.cliente_id, 'O cliente') || ' aprovou a entrega',
      'Serviço concluído.', jsonb_build_object('tela', 'chat', 'pedido', p_pedido));
  elsif p_acao = 'ajuste' then
    if e.numero <> 1 or escrito is null or char_length(escrito) > 1000 then
      raise exception 'ajuste_invalido';
    end if;
    update public.trabalhos_distancia set ajuste = escrito, mudou_em = now()
      where pedido_id = p_pedido;
    update public.pedidos set situacao = 'em_servico',
        profissional_concluiu_em = null where id = p_pedido;
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(d.cliente_id, 'O cliente') || ' pediu um ajuste',
      left(escrito, 120), jsonb_build_object('tela', 'chat', 'pedido', p_pedido));
  elsif p_acao = 'reembolso' then
    if e.numero <> 2 or escrito is null or char_length(escrito) > 300 then
      raise exception 'reembolso_invalido';
    end if;
    update public.trabalhos_distancia set reembolso_motivo = escrito,
        em_analise_desde = now(), mudou_em = now()
      where pedido_id = p_pedido;
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(d.cliente_id, 'O cliente') || ' pediu reembolso',
      'O suporte vai analisar e decidir.',
      jsonb_build_object('tela', 'chat', 'pedido', p_pedido));
  else
    raise exception 'etapa_invalida';
  end if;
  return private.distancia_json(p_pedido);
end $$;

-- RN-105: passou o prazo e não chegou nenhuma entrega.
create function public.pedir_sinal_de_volta(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  t public.trabalhos_distancia;
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.cliente_id is distinct from private.minha_pessoa() then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into t from public.trabalhos_distancia
    where pedido_id = p_pedido for update;
  if t.sinal_situacao = 'em_analise' then
    return private.distancia_json(p_pedido);
  end if;
  if t.pedido_id is null or d.situacao <> 'em_servico' or t.prazo_em > now()
     or exists (select 1 from public.entregas_distancia
                where pedido_id = p_pedido and tipo = 'entrega') then
    raise exception 'etapa_invalida';
  end if;
  if t.sinal_situacao = 'guardado' then
    update public.trabalhos_distancia set sinal_situacao = 'em_analise',
        em_analise_desde = now(), mudou_em = now()
      where pedido_id = p_pedido;
  else
    -- Sem sinal não há o que o suporte decidir: encerra sem custo.
    update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
        cancelado_por = 'tatu', deslocamento_centavos = 0
      where id = p_pedido;
  end if;
  return private.distancia_json(p_pedido);
end $$;

-- ---------------------------------------------------------------------
-- O cliente cancela antes da 1ª entrega (RN-103). Prévia não é entrega.
-- ---------------------------------------------------------------------
-- A última notícia do profissional: mensagem ou prévia (ou o começo).
create function private.ultima_noticia(p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select greatest(d.valor_confirmado_em,
      (select max(m.criada_em) from public.mensagens m
        where m.conversa_id = t.conversa_id and m.autor_id = d.profissional_id),
      (select max(e.enviada_em) from public.entregas_distancia e
        where e.pedido_id = p))
  from public.trabalhos_distancia t
  join public.pedidos d on d.id = t.pedido_id
  where t.pedido_id = p
$$;

-- O que acontece se cancelar agora. O sinal volta: até 10 minutos depois de
-- confirmar, sem prévia; ou com o profissional há 24 horas sem mandar
-- mensagem nem prévia. Nulo = não dá para cancelar.
create function private.cancelar_distancia_agora(p uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'sinal_centavos', x.sinal_centavos,
    'sinal_volta', x.sinal_centavos = 0
      or coalesce(x.cedo > now(), false) or x.sumiu <= now(),
    -- Quando a resposta acima muda sozinha.
    'volta_ate', case when x.sinal_centavos > 0 and x.cedo > now() then x.cedo end,
    'volta_desde', case when x.sinal_centavos > 0 then x.sumiu end)
  from (
    select t.sinal_centavos,
      case when not exists (select 1 from public.entregas_distancia e
          where e.pedido_id = p) then d.valor_confirmado_em
        + make_interval(mins => private.config('cancelar_sinal_minutos', 10)) end as cedo,
      private.ultima_noticia(p)
        + make_interval(hours => private.config('cancelar_sumiu_horas', 24)) as sumiu
    from public.trabalhos_distancia t
    join public.pedidos d on d.id = t.pedido_id
    where t.pedido_id = p and d.situacao = 'em_servico'
      and t.sinal_situacao in ('sem_sinal', 'guardado')
      and not exists (select 1 from public.entregas_distancia e
        where e.pedido_id = p and e.tipo = 'entrega')) x
$$;

-- `p_sinal_volta` é o que a tela mostrou. Se piorou enquanto ele lia (passou
-- dos 10 minutos, chegou mensagem), não cancela: a tela mostra de novo.
create function public.cancelar_distancia(
  p_pedido uuid, p_sinal_volta boolean, p_motivo text default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  t public.trabalhos_distancia;
  agora jsonb;
  volta boolean;
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.cliente_id is distinct from private.minha_pessoa() then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into t from public.trabalhos_distancia
    where pedido_id = p_pedido for update;
  if d.situacao = 'cancelado' and d.cancelado_por = 'cliente' then
    return private.distancia_json(p_pedido); -- tocou duas vezes
  end if;
  agora := private.cancelar_distancia_agora(p_pedido);
  if agora is null then
    raise exception 'etapa_invalida';
  end if;
  if p_motivo is not null and p_motivo not in
     ('resolvi_sozinho', 'achei_caro', 'demorando', 'outro') then
    raise exception 'motivo_invalido';
  end if;
  volta := (agora ->> 'sinal_volta')::boolean;
  if not volta and coalesce(p_sinal_volta, true) then
    raise exception 'sinal_mudou';
  end if;
  if t.sinal_situacao = 'guardado' then
    update public.trabalhos_distancia set mudou_em = now(),
        sinal_situacao = case when volta then 'devolvido' else 'liberado' end
      where pedido_id = p_pedido;
  end if;
  update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
      cancelado_por = 'cliente', deslocamento_centavos = 0
    where id = p_pedido;
  if p_motivo is not null then
    insert into public.motivos_cancelamento (pedido_id, motivo)
      values (p_pedido, p_motivo);
  end if;
  return private.distancia_json(p_pedido);
end $$;

-- ---------------------------------------------------------------------
-- O que o chat mostra
-- ---------------------------------------------------------------------
-- RN-103: o lembrete ao profissional calado (aviso do celular e do topo do
-- app). As horas que faltam saem dos prazos configurados.
create function private.lembrete_distancia(p uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('em', t.lembrado_em,
    'titulo', 'Dê notícias para ' || case c.genero when 'mulher' then 'a '
        when 'homem' then 'o ' else '' end
      || private.primeiro_nome(d.cliente_id, 'o cliente'),
    'texto', 'Mande uma mensagem ou uma prévia em até ' || h.horas
      || case when h.horas = 1 then ' hora' else ' horas' end
      || '. Depois disso, se ' || case c.genero when 'mulher' then 'ela'
        when 'homem' then 'ele' else 'o cliente' end
      || ' cancelar, o sinal volta para '
      || case when c.genero = 'mulher' then 'ela.' else 'ele.' end)
  from public.trabalhos_distancia t
  join public.pedidos d on d.id = t.pedido_id
  join public.pessoas c on c.id = d.cliente_id
  cross join lateral (select greatest(1, ceil(extract(epoch from t.lembrado_de
      + make_interval(hours => private.config('cancelar_sumiu_horas', 24))
      - t.lembrado_em) / 3600))::integer as horas) h
  where t.pedido_id = p and t.lembrado_em is not null
    -- Escreveu depois: o lembrete deixa de valer.
    and t.lembrado_de = private.ultima_noticia(p)
$$;

create function private.distancia_json(p uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'situacao', d.situacao,
    'agora', now(),
    'prazo_em', t.prazo_em,
    'sinal_centavos', t.sinal_centavos,
    'sinal_situacao', t.sinal_situacao,
    'servico_centavos', (select v.servico_centavos from public.propostas v
      where v.pedido_id = p and v.situacao = 'confirmada'
      order by v.criada_em desc limit 1),
    'lembrete', case when d.situacao = 'em_servico'
        and d.profissional_id = private.minha_pessoa()
      then private.lembrete_distancia(p) end,
    'ajuste', t.ajuste,
    'reembolso_motivo', t.reembolso_motivo,
    'em_analise_desde', t.em_analise_desde,
    'decisao', t.decisao,
    'devolvido_centavos', t.devolvido_centavos,
    'aprova_sozinha_em', case when d.situacao = 'aguardando_confirmacao'
        and t.em_analise_desde is null then d.profissional_concluiu_em
        + make_interval(hours => private.config('aprovar_entrega_horas', 48)) end,
    'aprovada_sozinha', d.confirmado_sozinho,
    'cancelar', case when d.cliente_id = private.minha_pessoa()
      then private.cancelar_distancia_agora(p) end,
    'arquivos', coalesce((select jsonb_agg(jsonb_build_object(
        'id', e.id, 'tipo', e.tipo, 'numero', e.numero, 'caminho', e.caminho,
        'link', e.link, 'nome', e.nome, 'bytes', e.bytes,
        'enviada_em', e.enviada_em,
        'expira_em', case when e.tipo = 'previa' then e.enviada_em
          + make_interval(hours => private.config('previa_horas', 24)) end)
        order by e.enviada_em)
      from public.entregas_distancia e where e.pedido_id = p), '[]'::jsonb))
  from public.trabalhos_distancia t
  join public.pedidos d on d.id = t.pedido_id
  where t.pedido_id = p
$$;

-- ---------------------------------------------------------------------
-- Sozinho, de minuto em minuto: 48 h sem resposta aprova (RN-100) e 20 h
-- sem notícia lembram o profissional, uma vez por silêncio (RN-103)
-- ---------------------------------------------------------------------
create function private.vigiar_distancia() returns void
language plpgsql security definer set search_path = '' as $$
declare
  d record;
  dados jsonb;
begin
  for d in select p.id, p.cliente_id, p.profissional_id from public.pedidos p
           join public.trabalhos_distancia t on t.pedido_id = p.id
           where p.situacao = 'aguardando_confirmacao' and t.em_analise_desde is null
             and p.profissional_concluiu_em <= now()
               - make_interval(hours => private.config('aprovar_entrega_horas', 48))
           for update of p skip locked loop
    update public.pedidos set situacao = 'concluido', concluido_em = now(),
        confirmado_sozinho = true where id = d.id;
    perform private.avisar(d.cliente_id, 'cliente', 'pagamento',
      'Entrega aprovada', 'O prazo para responder acabou e o serviço foi concluído.',
      jsonb_build_object('tela', 'chat', 'pedido', d.id));
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      'Entrega aprovada', 'O prazo do cliente acabou e o serviço foi concluído.',
      jsonb_build_object('tela', 'chat', 'pedido', d.id));
  end loop;

  -- Só com sinal guardado: sem ele, o cliente já cancela sem custo.
  for d in select p.id, p.profissional_id, n.em, x.fim
           from public.pedidos p
           join public.trabalhos_distancia t on t.pedido_id = p.id
           cross join lateral (select private.ultima_noticia(p.id) as em) n
           cross join lateral (select n.em + make_interval(hours =>
             private.config('cancelar_sumiu_horas', 24)) as fim) x
           where p.situacao = 'em_servico' and t.sinal_situacao = 'guardado'
             and t.lembrado_de is distinct from n.em and x.fim > now()
             and n.em <= now() - make_interval(hours =>
               private.config('lembrar_noticias_horas', 20))
             and not exists (select 1 from public.entregas_distancia e
               where e.pedido_id = p.id and e.tipo = 'entrega')
             and not private.bloqueados(p.cliente_id, p.profissional_id)
           for update of t skip locked loop
    update public.trabalhos_distancia set lembrado_de = d.em,
        lembrado_em = now(), mudou_em = now() where pedido_id = d.id;
    dados := private.lembrete_distancia(d.id);
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      dados ->> 'titulo', dados ->> 'texto',
      jsonb_build_object('tela', 'chat', 'pedido', d.id),
      greatest(60, extract(epoch from d.fim - now())::integer));
  end loop;
end $$;
select cron.schedule('tatu-vigiar-distancia', '* * * * *',
                     'select private.vigiar_distancia()');

-- ---------------------------------------------------------------------
-- O suporte decide (RN-104, RN-105, RN-106)
-- ---------------------------------------------------------------------
create function public.painel_distancia() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  return coalesce((select jsonb_agg(private.distancia_json(t.pedido_id)
      || jsonb_build_object('pedido', t.pedido_id,
        'caso', case when t.reembolso_motivo is null then 'sinal' else 'reembolso' end,
        'servico_centavos', (select v.servico_centavos from public.propostas v
          where v.pedido_id = t.pedido_id and v.situacao = 'confirmada'),
        'profissao', d.profissao, 'descricao', d.descricao)
      order by t.em_analise_desde)
    from public.trabalhos_distancia t join public.pedidos d on d.id = t.pedido_id
    where t.em_analise_desde is not null and t.decidido_em is null), '[]'::jsonb);
end $$;

-- Reembolso: 'tudo', 'parte' (com o valor) ou 'nada' do restante; o sinal
-- fica com o profissional. Sinal: 'sinal_volta' ou 'sinal_fica' (continua).
create function public.painel_decidir_distancia(
  p_pedido uuid, p_decisao text, p_devolver_centavos integer default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  t public.trabalhos_distancia;
  restante integer;
  volta integer;
  dados jsonb := jsonb_build_object('tela', 'chat', 'pedido', p_pedido);
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  select * into d from public.pedidos where id = p_pedido for update;
  select * into t from public.trabalhos_distancia
    where pedido_id = p_pedido for update;
  if t.em_analise_desde is null or t.decidido_em is not null then
    raise exception 'etapa_invalida';
  end if;
  if t.reembolso_motivo is not null then
    select servico_centavos - t.sinal_centavos into restante from public.propostas
      where pedido_id = p_pedido and situacao = 'confirmada';
    volta := case p_decisao when 'tudo' then restante when 'nada' then 0
                            when 'parte' then p_devolver_centavos end;
    if volta is null or (p_decisao = 'parte' and (volta <= 0 or volta >= restante)) then
      raise exception 'decisao_invalida';
    end if;
    update public.pedidos set
        situacao = case when p_decisao = 'tudo' then 'cancelado' else 'concluido' end,
        cancelado_em = case when p_decisao = 'tudo' then now() end,
        cancelado_por = case when p_decisao = 'tudo' then 'tatu' end,
        concluido_em = case when p_decisao <> 'tudo' then now() end
      where id = p_pedido;
  elsif p_decisao = 'sinal_volta' then
    volta := t.sinal_centavos;
    update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
        cancelado_por = 'tatu', deslocamento_centavos = 0 where id = p_pedido;
    insert into public.sinais_sem_entrega (pedido_id, profissional_id)
      values (p_pedido, d.profissional_id);
    if (select count(*) from public.sinais_sem_entrega
        where profissional_id = d.profissional_id
          and em > now() - make_interval(days => private.config('sinais_janela_dias', 30)))
       >= private.config('sinais_para_pausar', 3) then
      update public.pessoas set situacao = 'pausada'
        where id = d.profissional_id and situacao = 'ativa';
      update public.profissionais set online = false
        where pessoa_id = d.profissional_id;
    end if;
  elsif p_decisao = 'sinal_fica' then
    -- Continua valendo, com um prazo novo para entregar.
    update public.trabalhos_distancia set sinal_situacao = 'guardado',
        em_analise_desde = null, mudou_em = now(),
        prazo_em = now() + make_interval(days => private.config('valor_aberto_dias', 7))
      where pedido_id = p_pedido;
  else
    raise exception 'decisao_invalida';
  end if;
  if p_decisao <> 'sinal_fica' then
    update public.trabalhos_distancia set decisao = p_decisao,
        devolvido_centavos = volta, decidido_por = private.minha_pessoa(),
        decidido_em = now(), mudou_em = now(),
        sinal_situacao = case when p_decisao = 'sinal_volta' then 'devolvido'
                              else sinal_situacao end
      where pedido_id = p_pedido;
  end if;
  perform private.avisar(d.cliente_id, 'cliente', 'pagamento', 'O suporte decidiu',
    case when p_decisao = 'sinal_fica' then 'O trabalho continua, com um prazo novo.'
         when volta > 0 then private.reais(volta) || ' voltam para você.'
         else 'O valor vai para o profissional.' end, dados);
  perform private.avisar(d.profissional_id, 'profissional', 'valor', 'O suporte decidiu',
    'Toque para ver.', dados);
end $$;

-- ---------------------------------------------------------------------
-- O que já existia, trocando só o que muda
-- ---------------------------------------------------------------------
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('public.confirmar_valor(uuid)',
     'update public.pedidos set situacao = ''valor_confirmado''',
     'if exists (select 1 from public.pedidos
             where id = p_pedido and modo = ''distancia'') then
    perform private.comecar_a_distancia(p_pedido, v.sinal_centavos);
    return;
  end if;
  update public.pedidos set situacao = ''valor_confirmado'''),
    -- A conclusão à distância é só pela entrega.
    ('public.confirmar_conclusao(uuid)',
     'where id = p_pedido and situacao = ''aguardando_confirmacao''',
     'where id = p_pedido and modo = ''local'' and situacao = ''aguardando_confirmacao'''),
    ('private.confirmar_sozinho()',
     'where situacao = ''aguardando_confirmacao''',
     'where modo = ''local'' and situacao = ''aguardando_confirmacao'''),
    -- O valor à distância vale 24 h (RN-229): a conversa não cai em 30 min.
    ('private.liberar_parados()',
     'private.ultima_atividade(x.id) < now() - interval ''30 minutes''',
     'private.ultima_atividade(x.id) < now()
               - case when x.modo = ''distancia'' then interval ''24 hours''
                      else interval ''30 minutes'' end'),
    ('public.conversa_do_pedido(uuid, timestamp with time zone)',
     '''situacao'', d.situacao,',
     '''situacao'', d.situacao,
    ''distancia'', private.distancia_json(d.id),'),
    ('public.conversa_do_pedido(uuid, timestamp with time zone)',
     '''servico_centavos'', v.servico_centavos,',
     '''servico_centavos'', v.servico_centavos,
        ''sinal_centavos'', v.sinal_centavos,'),
    ('private.aviso_proposta()',
     ''' · Pode ir até o endereço.''',
     'case when d.modo = ''distancia'' then '' · Pode começar.''
             else '' · Pode ir até o endereço.'' end'),
    ('private.aviso_pedido()',
     '''Confirme o serviço de '' || pro, ''Toque para confirmar.''',
     'case when new.modo = ''distancia'' then pro || '' enviou a entrega''
           else ''Confirme o serviço de '' || pro end,
      case when new.modo = ''distancia'' then ''Toque para ver e responder.''
           else ''Toque para confirmar.'' end'),
    ('private.aviso_cancelamento()',
     'else ''Não conta contra você.'' end',
     'when exists (select 1 from public.trabalhos_distancia t
                where t.pedido_id = new.id and t.sinal_centavos > 0)
           then (select case when t.sinal_situacao = ''liberado''
                   then ''O sinal de '' || private.reais_curto(t.sinal_centavos) || '' é seu, menos a taxa do Tatu.''
                   else ''O sinal voltou para o cliente.'' end
                 from public.trabalhos_distancia t where t.pedido_id = new.id)
           else ''Não conta contra você.'' end'),
    -- O sinal que ficou com o profissional aparece no pedido cancelado.
    ('public.minhas_conversas()',
     '''deslocamento_km'', d.deslocamento_km,',
     '''deslocamento_km'', d.deslocamento_km,
          ''sinal_centavos'', (select t.sinal_centavos
            from public.trabalhos_distancia t where t.pedido_id = d.id),
          ''sinal_situacao'', (select t.sinal_situacao
            from public.trabalhos_distancia t where t.pedido_id = d.id),'),
    -- O trabalho à distância vai junto, para os dois (também ao reabrir).
    ('public.minhas_conversas()',
     '''encerramento'', d.encerramento,',
     '''encerramento'', d.encerramento,
          ''distancia'', private.distancia_json(d.id) - ''agora'','),
    -- Encerrado pelo suporte também é história: teve valor confirmado.
    ('public.meus_pedidos_concluidos()',
     'd.cancelado_por in (''cliente'',''profissional'')',
     '(d.cancelado_por in (''cliente'',''profissional'')
              or exists (select 1 from public.trabalhos_distancia t
                         where t.pedido_id = d.id))'),
    ('public.meus_servicos()',
     'd.cancelado_por in (''cliente'', ''profissional'')',
     '(d.cancelado_por in (''cliente'', ''profissional'')
                  or exists (select 1 from public.trabalhos_distancia t
                             where t.pedido_id = d.id))'),
    -- RN-103: o que o profissional recebe à distância.
    ('public.meus_servicos()',
     '''deslocamento_km'', d.deslocamento_km,',
     '''deslocamento_km'', d.deslocamento_km,
      ''sinal_pago_centavos'', (select t.sinal_centavos
        from public.trabalhos_distancia t
        where t.pedido_id = d.id and t.sinal_situacao = ''liberado''),
      ''devolvido_centavos'', (select t.devolvido_centavos
        from public.trabalhos_distancia t where t.pedido_id = d.id),'),
    ('public.meus_pedidos_concluidos()',
     '''cancelado_em'', d.cancelado_em,',
     '''cancelado_em'', d.cancelado_em,
      ''devolvido_centavos'', (select t.devolvido_centavos
        from public.trabalhos_distancia t where t.pedido_id = d.id),
      ''entregas'', (select jsonb_agg(jsonb_build_object(''id'', x.id,
          ''tipo'', x.tipo, ''numero'', x.numero, ''caminho'', x.caminho,
          ''nome'', x.nome, ''bytes'', x.bytes, ''enviada_em'', x.enviada_em)
          order by x.numero)
        from public.entregas_distancia x
        where x.pedido_id = d.id and x.tipo = ''entrega''),
      ''sinal_pago_centavos'', (select t.sinal_centavos
        from public.trabalhos_distancia t
        where t.pedido_id = d.id and t.sinal_situacao = ''liberado''),'),
    -- RN-249: à distância só conta com a entrega aprovada.
    ('public.avaliar(uuid, integer, text[], text)',
     'd.iniciado_em is not null',
     'd.iniciado_em is not null and not exists (
              select 1 from public.trabalhos_distancia t
              where t.pedido_id = d.id and t.reembolso_motivo is not null)')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: % em %', t.antigo, t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Quem pode chamar
-- ---------------------------------------------------------------------
revoke execute on function
  private.sinal_da_contraproposta(), private.comecar_a_distancia(uuid, integer),
  private.distancia_json(uuid), private.vigiar_distancia(),
  private.cancelar_distancia_agora(uuid), private.ultima_noticia(uuid),
  private.lembrete_distancia(uuid),
  private.envio_de_entrega(text), private.vejo_entrega(text)
  from public, anon, authenticated;
grant execute on function private.envio_de_entrega(text), private.vejo_entrega(text)
  to authenticated;
revoke execute on function
  public.enviar_entrega(uuid, text, text, text, uuid),
  public.responder_entrega(uuid, uuid, text, text),
  public.pedir_sinal_de_volta(uuid),
  public.cancelar_distancia(uuid, boolean, text),
  public.painel_distancia(),
  public.painel_decidir_distancia(uuid, text, integer)
  from public, anon;
grant execute on function
  public.enviar_entrega(uuid, text, text, text, uuid),
  public.responder_entrega(uuid, uuid, text, text),
  public.pedir_sinal_de_volta(uuid),
  public.cancelar_distancia(uuid, boolean, text),
  public.painel_distancia(),
  public.painel_decidir_distancia(uuid, text, integer)
  to authenticated;

notify pgrst, 'reload schema';
