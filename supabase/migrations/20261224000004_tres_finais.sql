-- 24/12/2026 (issue #335): três finais do atendimento que só existiam no
-- celular do profissional. O pedido continuava aberto para o cliente.
--
-- * "Encerrar e cobrar só a visita" (RN-33): na hora, sem confirmação. Só
--   depois do código da porta e com visita combinada maior que zero.
-- * "Cliente não apareceu" (RN-81, RN-250): só depois de 10 minutos de
--   espera no endereço; cobra só o deslocamento e conta ausência (RN-82).
-- * Longe do endereço por mais de 5 minutos (RN-253): o servidor encerra,
--   sem custo, e conta 1 abandono (RN-79).
--
-- PROVISÓRIO: "espera_sem_local" = 1 enquanto se testa sem pagamento (o
-- "Cheguei" libera de qualquer lugar): quem nunca foi visto no endereço não
-- é medido. Pôr 0 junto com o pagamento de verdade (#89).
-- A cobrança também é só o valor guardado. As faltas contam; a pausa por
-- ausência e por visita sem serviço (RN-82, RN-255, RN-63) ainda não.
--
-- Pode ser aplicada antes do app novo.
begin;

insert into public.configuracoes (chave, valor, sobre) values
  ('espera_minutos', 10, 'RN-81: espera até liberar "Cliente não apareceu" (o app mostra 10: mudar os dois juntos)'),
  ('espera_raio_metros', 200, 'RN-253: até quantos metros do endereço a espera conta'),
  ('espera_volta_minutos', 5, 'RN-253: longe por mais que isto, o atendimento acaba'),
  ('espera_sem_local', 1, 'TESTE: 1 = quem nunca foi visto no endereço não é medido. Pôr 0 com o pagamento de verdade')
on conflict (chave) do nothing;

alter table public.pedidos
  add column encerramento text
    check (encerramento in ('so_visita', 'nao_apareceu', 'longe')),
  add column visita_cobrada_centavos integer not null default 0
    check (visita_cobrada_centavos >= 0);

-- Ausências do cliente (RN-82, RN-255). O app não lê.
create table public.ausencias (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  cliente_id uuid not null references public.pessoas (id) on delete cascade,
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  em timestamptz not null default now()
);
create index on public.ausencias (cliente_id, em);
create index on public.ausencias (profissional_id, em);
alter table public.ausencias enable row level security;
revoke all on public.ausencias from anon, authenticated;

-- A espera na porta. Guarda só tempos, nunca a posição.
create table private.esperas (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  perto_em timestamptz,                    -- 1ª vez visto no endereço
  longe_desde timestamptz,
  fora_segundos integer not null default 0 -- já voltou; não conta na espera
);
alter table private.esperas enable row level security;

-- Segundos de espera que contam até agora.
create function private.espera_contada(d public.pedidos) returns integer
language sql stable security definer set search_path = '' as $$
  select case
    when d.chegou_em is null then 0
    when e.perto_em is null
      and private.config('espera_sem_local', 1) = 0 then 0
    else greatest(0, extract(epoch from
      coalesce(e.longe_desde, now()) - d.chegou_em)::integer
      - coalesce(e.fora_segundos, 0))
    end
  from (select 1) u left join private.esperas e on e.pedido_id = d.id
$$;

-- RN-63: visitas sem serviço entre as últimas 8.
create function private.visitas_sem_servico(p uuid) returns integer
language sql stable security definer set search_path = '' as $$
  select count(*) filter (where x.encerramento = 'so_visita')::integer
  from (select d.encerramento from public.pedidos d
        where d.profissional_id = p and d.modo = 'local'
          and (d.situacao in ('aguardando_confirmacao', 'concluido')
               or d.encerramento = 'so_visita')
        order by d.iniciado_em desc nulls last limit 8) x
$$;

-- O pedido acaba. Quem chama já travou e conferiu.
create function private.encerrar_atendimento(
  p uuid, p_fim text, p_deslocamento integer, p_km numeric, p_visita integer)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
      cancelado_por = 'profissional', encerramento = p_fim,
      deslocamento_centavos = p_deslocamento, deslocamento_km = p_km,
      visita_cobrada_centavos = p_visita
    where id = p;
  update public.propostas set situacao = 'expirada'
    where pedido_id = p and situacao = 'pendente';
  delete from private.esperas where pedido_id = p;
end $$;

-- RN-253: passou do tempo longe.
create function private.encerrar_longe(d public.pedidos) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.encerrar_atendimento(d.id, 'longe', 0, null, 0);
  insert into public.abandonos (profissional_id, pedido_id)
    values (d.profissional_id, d.id);
  -- RN-79: 3 abandonos em 30 dias pausam a conta (igual a liberar_parados).
  if (select count(*) from public.abandonos
      where profissional_id = d.profissional_id
        and em > now() - interval '30 days') >= 3 then
    update public.pessoas set situacao = 'pausada'
      where id = d.profissional_id and situacao = 'ativa';
    update public.profissionais set online = false
      where pessoa_id = d.profissional_id;
  end if;
end $$;

-- O pedido, travado, se for deste profissional.
create function private.meu_atendimento(p uuid) returns public.pedidos
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  select * into d from public.pedidos where id = p for update;
  if d.id is null
     or d.profissional_id is distinct from private.minha_pessoa() then
    raise exception 'pedido_nao_encontrado';
  end if;
  return d;
end $$;

-- App: a posição enquanto espera na porta. Devolve quanto da espera já
-- contou e há quanto tempo está longe (segundos).
create function public.esperar_no_endereco(
  p_pedido uuid, p_lat double precision, p_lng double precision)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos := private.meu_atendimento(p_pedido);
  e private.esperas;
  metros numeric;
begin
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  if d.situacao <> 'chegou' then return null; end if;
  metros := case when d.latitude is not null then round(extensions.st_distance(
    extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography)) end;

  insert into private.esperas (pedido_id) values (d.id) on conflict do nothing;
  select * into e from private.esperas where pedido_id = d.id;
  if e.longe_desde <= now() - make_interval(
       mins => private.config('espera_volta_minutos', 5)) then
    perform private.encerrar_longe(d);
    return jsonb_build_object('acabou', true);
  end if;

  if coalesce(metros, 0) <= private.config('espera_raio_metros', 200) then
    update private.esperas set
        perto_em = coalesce(perto_em, now()),
        fora_segundos = fora_segundos
          + coalesce(extract(epoch from now() - longe_desde)::integer, 0),
        longe_desde = null
      where pedido_id = d.id returning * into e;
  elsif e.longe_desde is null and (e.perto_em is not null
        or private.config('espera_sem_local', 1) = 0) then
    update private.esperas set longe_desde = now()
      where pedido_id = d.id returning * into e;
  end if;
  return jsonb_build_object(
    'espera', private.espera_contada(d),
    'longe', extract(epoch from now() - e.longe_desde)::integer);
end $$;

-- App: RN-81. Repetir (fila sem internet) devolve o mesmo.
create function public.cliente_nao_apareceu(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos := private.meu_atendimento(p_pedido);
  km numeric;
  visita integer;
  custo integer;
begin
  if d.encerramento = 'nao_apareceu' then
    return jsonb_build_object('centavos', d.deslocamento_centavos);
  end if;
  if d.situacao <> 'chegou' then raise exception 'etapa_invalida'; end if;
  if exists (select 1 from private.esperas
             where pedido_id = d.id and longe_desde is not null) then
    raise exception 'longe_do_endereco';
  end if;
  -- 5 s de folga: o relógio do app começa no toque.
  if private.espera_contada(d) < private.config('espera_minutos', 10) * 60 - 5 then
    raise exception 'espera_nao_acabou';
  end if;
  select c.distancia_km into km from public.chamados c
    where c.pedido_id = d.id and c.profissional_id = d.profissional_id;
  select x.visita_centavos into visita from public.propostas x
    where x.pedido_id = d.id and x.situacao = 'confirmada'
    order by x.criada_em desc limit 1;
  custo := private.taxa_deslocamento(coalesce(km, 0), visita);
  perform private.encerrar_atendimento(d.id, 'nao_apareceu', custo, coalesce(km, 0), 0);
  insert into public.ausencias (pedido_id, cliente_id, profissional_id)
    values (d.id, d.cliente_id, d.profissional_id);
  return jsonb_build_object('centavos', custo);
end $$;

-- App: RN-33. Encerra na hora e registra só a visita que o cliente aceitou.
create function public.encerrar_so_visita(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos := private.meu_atendimento(p_pedido);
  visita integer;
begin
  if d.encerramento = 'so_visita' then
    return jsonb_build_object('centavos', d.visita_cobrada_centavos);
  end if;
  -- "em_servico" só existe depois do código certo (RN-39).
  if d.situacao <> 'em_servico' or d.modo <> 'local' or d.iniciado_em is null then
    raise exception 'etapa_invalida';
  end if;
  select x.visita_centavos into visita from public.propostas x
    where x.pedido_id = d.id and x.situacao = 'confirmada'
    order by x.criada_em desc limit 1;
  if coalesce(visita, 0) <= 0 then raise exception 'sem_visita'; end if;
  perform private.encerrar_atendimento(d.id, 'so_visita', 0, null, visita);
  return jsonb_build_object('centavos', visita);
end $$;

-- O app fechou ou ficou sem internet longe do endereço.
create function private.vigiar_esperas() returns void
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  for d in select x.* from public.pedidos x
           join private.esperas e on e.pedido_id = x.id
           where x.situacao = 'chegou' and e.longe_desde <= now()
             - make_interval(mins => private.config('espera_volta_minutos', 5))
           for update of x skip locked loop
    perform private.encerrar_longe(d);
  end loop;
  -- Esperas que acabaram de outro jeito (código, cancelamento).
  delete from private.esperas e using public.pedidos x
    where x.id = e.pedido_id and x.situacao <> 'chegou';
end $$;
select cron.schedule('tatu-vigiar-esperas', '* * * * *',
                     'select private.vigiar_esperas()');

create function private.aviso_encerramento() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  pro text := private.com_artigo(new.profissional_id);
  dados jsonb := jsonb_build_object('tela', 'encerrado', 'pedido', new.id);
begin
  case new.encerramento
  when 'so_visita' then
    perform private.avisar(new.cliente_id, 'cliente', 'pagamento',
      pro || ' encerrou o atendimento',
      'Você paga só a visita: ' || replace(private.reais(new.visita_cobrada_centavos), ',00', '') || '.',
      dados);
  when 'nao_apareceu' then
    perform private.avisar(new.cliente_id, 'cliente', 'pagamento',
      'Você não estava no local',
      'Você paga só o deslocamento: ' || replace(private.reais(new.deslocamento_centavos), ',00', '') || '.',
      dados);
  when 'longe' then
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      pro || ' teve um imprevisto',
      'O atendimento foi cancelado. Nada foi cobrado.', dados);
    perform private.avisar(new.profissional_id, 'profissional', 'conta',
      'Atendimento encerrado',
      'Você ficou longe do endereço por mais de '
        || private.config('espera_volta_minutos', 5)
        || ' min. Nada foi cobrado e conta 1 abandono.', dados);
  end case;
  return null;
end $$;
create trigger aviso_encerramento after update of encerramento on public.pedidos
  for each row when (new.encerramento is not null and old.encerramento is null)
  execute function private.aviso_encerramento();

-- O app recebe como acabou. Muda só o trecho na função que está no banco.
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('public.conversa_do_pedido(uuid, timestamptz)',
     '''por'', d.cancelado_por,',
     '''por'', d.cancelado_por,
        ''encerramento'', d.encerramento,
        ''visita_centavos'', d.visita_cobrada_centavos,'),
    ('public.minhas_conversas()',
     '''cancelado_por'', d.cancelado_por,',
     '''cancelado_por'', d.cancelado_por,
          ''encerramento'', d.encerramento,
          ''visita_cobrada_centavos'', d.visita_cobrada_centavos,'),
    ('public.meus_servicos()',
     '''cancelado_por'', d.cancelado_por,',
     '''cancelado_por'', d.cancelado_por,
      ''encerramento'', d.encerramento,
      ''visita_cobrada_centavos'', d.visita_cobrada_centavos,'),
    ('public.meus_pedidos_concluidos()',
     '''cancelado_em'', d.cancelado_em,',
     '''cancelado_em'', d.cancelado_em,
      ''cancelado_por'', d.cancelado_por,
      ''encerramento'', d.encerramento,
      ''visita_cobrada_centavos'', d.visita_cobrada_centavos,')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

revoke execute on function
  private.espera_contada(public.pedidos), private.visitas_sem_servico(uuid),
  private.encerrar_atendimento(uuid, text, integer, numeric, integer),
  private.encerrar_longe(public.pedidos), private.meu_atendimento(uuid),
  private.vigiar_esperas(), private.aviso_encerramento()
  from public, anon, authenticated;
revoke execute on function
  public.esperar_no_endereco(uuid, double precision, double precision),
  public.cliente_nao_apareceu(uuid), public.encerrar_so_visita(uuid)
  from public, anon;
grant execute on function
  public.esperar_no_endereco(uuid, double precision, double precision),
  public.cliente_nao_apareceu(uuid), public.encerrar_so_visita(uuid)
  to authenticated;

commit;
notify pgrst, 'reload schema';
