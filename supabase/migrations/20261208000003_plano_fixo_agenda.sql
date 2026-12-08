-- 08/12/2026 (issue #93, parte 2 de 3 da #84): agenda e visitas do plano
-- fixo pelo servidor (RN-146, RN-147, RN-148, RN-205, RN-236, RN-242).
-- Ao confirmar, o servidor marca as visitas do período. O profissional
-- avisa "Não vou nesta semana"; 2 semanas seguidas avisam o cliente e a
-- 3ª pausa o plano sozinho. Pausar e cancelar um plano ativo valem do
-- próximo período. O período fecha sozinho quando acaba (na consulta
-- `meus_planos`): registra a cobrança (ainda simulada, #89), aplica a
-- pausa ou o cancelamento pedido e marca o período seguinte. A pausa dura
-- no máximo 60 dias, com aviso 7 dias antes.
-- Os avisos vão para o canal do Tatu de cada um (`mensagens_tatu`).

alter table public.planos_fixos
  add column inicio_periodo timestamptz,
  add column no_proximo_periodo text
    check (no_proximo_periodo in ('pausado', 'cancelado')),
  add column pausado_em timestamptz,
  add column aviso_fim_pausa boolean not null default false,
  add column semanas_sem_visita int not null default 0,
  add column ultimo_nao_vou timestamptz;

create table public.visitas_plano (
  id uuid primary key default gen_random_uuid(),
  plano_id uuid not null references public.planos_fixos (id) on delete cascade,
  dia timestamptz not null,
  situacao text not null default 'agendada' check (situacao in (
    'agendada', 'a_caminho', 'em_servico', 'feita', 'nao_vai', 'faltou',
    'suspensa', 'sem_pagamento')),
  unique (plano_id, dia)
);

-- RN-146/RN-233: cada período fechado (valores ainda simulados, #89).
create table public.cobrancas_plano (
  id uuid primary key default gen_random_uuid(),
  plano_id uuid not null references public.planos_fixos (id) on delete cascade,
  inicio_periodo timestamptz not null,
  visitas_feitas int not null,
  total_centavos int not null,
  comissao_centavos int not null,
  visitas jsonb not null default '[]'::jsonb,
  em timestamptz not null default now()
);
create index on public.cobrancas_plano (plano_id, em);

alter table public.visitas_plano enable row level security;
alter table public.cobrancas_plano enable row level security;

-- ---------------------------------------------------------------------
-- Datas do jeito do app (horário de Brasília)
-- ---------------------------------------------------------------------

-- "terça"
create function private.dia_longo(t timestamptz) returns text
language sql stable set search_path = '' as $$
  select (array['segunda','terça','quarta','quinta','sexta','sábado',
                'domingo'])[extract(isodow from t at time zone
                'America/Sao_Paulo')::int]
$$;

-- "25 nov"
create function private.dia_mes(t timestamptz) returns text
language sql stable set search_path = '' as $$
  select extract(day from t at time zone 'America/Sao_Paulo')::int || ' ' ||
    (array['jan','fev','mar','abr','mai','jun','jul','ago','set','out',
           'nov','dez'])[extract(month from t at time zone
           'America/Sao_Paulo')::int]
$$;

-- "9h" ou "9h30"
create function private.hora_curta(h text) returns text
language sql stable set search_path = '' as $$
  select case when split_part(h, ':', 2) in ('', '00')
    then split_part(h, ':', 1) || 'h'
    else split_part(h, ':', 1) || 'h' || split_part(h, ':', 2) end
$$;

-- Fim (exclusivo) do período que começou em [p_inicio]: o 1º dia do mês
-- seguinte (mensal) ou a segunda-feira seguinte (semanal), à meia-noite.
create function private.fim_periodo(p_inicio timestamptz, p_frequencia text)
returns timestamptz
language plpgsql stable set search_path = '' as $$
declare
  d date := (p_inicio at time zone 'America/Sao_Paulo')::date;
begin
  if p_frequencia = 'mensal' then
    d := (date_trunc('month', d) + interval '1 month')::date;
  else
    d := d + (8 - extract(isodow from d)::int);
  end if;
  return d::timestamp at time zone 'America/Sao_Paulo';
end $$;

-- Mensagem do Tatu para uma pessoa (uma vez por chave).
create function private.avisar_tatu(
  p_pessoa uuid, p_perfil text, p_chave text, p_conteudo jsonb
) returns void
language sql security definer set search_path = '' as $$
  insert into public.mensagens_tatu (pessoa_id, perfil, chave, conteudo)
    values (p_pessoa, p_perfil, p_chave, p_conteudo)
  on conflict (pessoa_id, perfil, chave) where pessoa_id is not null
    do nothing
$$;

-- ---------------------------------------------------------------------
-- Agenda
-- ---------------------------------------------------------------------

-- Marca as visitas do período que começa em [p_inicio]: os dias do
-- plano, semana a semana, a partir da semana em que ainda dá tempo.
create function private.agendar_plano(p_plano uuid, p_inicio timestamptz)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos;
  total int;
  semanas int;
  base date;
  marcadas int := 0;
  s int := 0;
  d int;
  hh int;
  mm int;
  dia timestamptz;
begin
  select * into p from public.planos_fixos where id = p_plano;
  update public.planos_fixos set inicio_periodo = p_inicio where id = p_plano;
  semanas := case when p.frequencia = 'mensal' then 4 else 1 end;
  total := p.visitas_por_semana * semanas;
  base := (p_inicio at time zone 'America/Sao_Paulo')::date;
  base := base - (extract(isodow from base)::int - 1);
  hh := split_part(p.horario, ':', 1)::int;
  mm := coalesce(nullif(split_part(p.horario, ':', 2), ''), '0')::int;
  while marcadas < total and s <= semanas + 1 loop
    foreach d in array p.dias loop
      exit when marcadas >= total;
      dia := ((base + 7 * s + d - 1)::timestamp
              + make_interval(hours => hh, mins => mm))
             at time zone 'America/Sao_Paulo';
      continue when s = 0 and dia < p_inicio;
      insert into public.visitas_plano (plano_id, dia) values (p_plano, dia)
        on conflict do nothing;
      marcadas := marcadas + 1;
    end loop;
    s := s + 1;
  end loop;
end $$;

-- Põe o plano em dia: fecha períodos que acabaram e confere a pausa.
create function private.avancar_plano(p_plano uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos;
  fim timestamptz;
  feitas int;
  total int;
  artigo text;
  nome text;
  cliente_nome text;
  i int := 0;
  texto text;
begin
  loop
    i := i + 1;
    exit when i > 24;  -- no máximo 2 anos de atraso por consulta
    select * into p from public.planos_fixos where id = p_plano for update;
    select case when s.genero = 'mulher' then 'a' else 'o' end,
           split_part(coalesce(s.nome, ''), ' ', 1)
      into artigo, nome
      from public.pessoas s where s.id = p.profissional_id;
    select split_part(coalesce(c.nome, ''), ' ', 1) into cliente_nome
      from public.pessoas c where c.id = p.cliente_id;

    -- RN-242: a pausa dura no máximo 60 dias; aviso 7 dias antes.
    if p.status = 'pausado' and p.pausado_em is not null then
      fim := p.pausado_em + interval '60 days';
      if now() >= fim then
        update public.planos_fixos
          set status = 'cancelado', encerrado_em = fim where id = p.id;
      elsif not p.aviso_fim_pausa and now() >= fim - interval '7 days' then
        update public.planos_fixos set aviso_fim_pausa = true
          where id = p.id;
        texto := 'O plano pausado termina em ' || private.dia_mes(fim);
        perform private.avisar_tatu(p.cliente_id, 'cliente',
          'fixo-fim-pausa-' || p.id, jsonb_build_object(
            'resumo', texto,
            'texto', texto || '. Para continuar, retome o plano antes disso.'));
        perform private.avisar_tatu(p.profissional_id, 'profissional',
          'fixo-fim-pausa-' || p.id, jsonb_build_object(
            'resumo', texto,
            'texto', texto || '. Para continuar, retome o plano antes disso.'));
      end if;
      exit;
    end if;

    exit when p.status <> 'ativo' or p.inicio_periodo is null
      or p.valor_centavos is null;
    fim := private.fim_periodo(p.inicio_periodo, p.frequencia);
    exit when now() < fim;

    -- RN-146: fecha o período: só as visitas feitas (cobrança simulada,
    -- comissão de exemplo de 10%).
    select count(*) into feitas from public.visitas_plano
      where plano_id = p.id and situacao = 'feita'
        and dia >= p.inicio_periodo and dia < fim;
    total := feitas * p.valor_centavos;
    insert into public.cobrancas_plano (
      plano_id, inicio_periodo, visitas_feitas, total_centavos,
      comissao_centavos, visitas)
    values (p.id, p.inicio_periodo, feitas, total, round(total * 0.10),
      coalesce((select jsonb_agg(jsonb_build_object(
          'dia', v.dia,
          'centavos', case when v.situacao = 'feita'
                           then p.valor_centavos end) order by v.dia)
        from public.visitas_plano v
        where v.plano_id = p.id and v.dia >= p.inicio_periodo
          and v.dia < fim), '[]'::jsonb));

    -- RN-236: uma avaliação por mês, pedida depois da última visita.
    if feitas > 0 then
      perform private.avisar_tatu(p.cliente_id, 'cliente',
        'fixo-avaliar-' || p.id || '-' || extract(epoch from fim)::bigint,
        jsonb_build_object(
          'resumo', 'Como foi o mês com ' || artigo || ' ' || nome || '?',
          'texto', 'O mês do plano fixo com ' || artigo || ' ' || nome ||
            ' terminou (' || feitas || ' ' ||
            case when feitas = 1 then 'visita' else 'visitas' end ||
            '). Uma avaliação vale pelo mês todo.'));
    end if;

    -- RN-148: o que foi pedido para o próximo período.
    if p.no_proximo_periodo = 'pausado' then
      update public.planos_fixos
        set status = 'pausado', no_proximo_periodo = null,
            pausado_em = fim, aviso_fim_pausa = false
        where id = p.id;
    elsif p.no_proximo_periodo = 'cancelado' then
      update public.planos_fixos
        set status = 'cancelado', no_proximo_periodo = null,
            encerrado_em = fim
        where id = p.id;
    else
      perform private.agendar_plano(p.id, fim);
    end if;
    -- O período novo pode já ter passado também: confere de novo.
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Ações
-- ---------------------------------------------------------------------

-- RN-144: confirmar agora também marca as visitas do período.
create or replace function public.confirmar_plano(p_plano uuid, p_cartao text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos := private.plano_pendente(p_plano, 'cliente');
  u public.propostas_plano := private.ultima_proposta(p_plano);
begin
  if u.id is null or u.do_cliente then
    raise exception 'nao_e_sua_vez';
  end if;
  update public.planos_fixos
    set status = 'ativo', valor_centavos = u.centavos,
        cartao = left(p_cartao, 60), aceitou_termos_em = now(),
        ativado_em = now()
    where id = p_plano;
  perform private.agendar_plano(p_plano, now());
end $$;

-- RN-147/RN-242: o profissional avisa "Não vou nesta semana" (sem
-- penalidade, não cobrada). 2 semanas seguidas: o cliente pode pausar ou
-- encerrar; 3: o plano pausa sozinho.
create function public.nao_vou_visita(p_visita uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  v public.visitas_plano;
  p public.planos_fixos;
  seguidas int;
  artigo text;
  nome text;
  cliente_artigo text;
  cliente_nome text;
  proxima timestamptz;
  texto text;
begin
  select * into v from public.visitas_plano where id = p_visita for update;
  select * into p from public.planos_fixos where id = v.plano_id for update;
  if v.id is null or p.profissional_id is distinct from eu then
    raise exception 'visita_nao_encontrada';
  end if;
  if p.status <> 'ativo' or v.situacao <> 'agendada' then
    raise exception 'visita_encerrada';
  end if;
  update public.visitas_plano set situacao = 'nao_vai' where id = v.id;
  seguidas := case
    when p.ultimo_nao_vou is not null and v.dia > p.ultimo_nao_vou
         and v.dia - p.ultimo_nao_vou <= interval '9 days'
    then p.semanas_sem_visita + 1 else 1 end;
  update public.planos_fixos
    set semanas_sem_visita = seguidas, ultimo_nao_vou = v.dia
    where id = p.id;

  select case when s.genero = 'mulher' then 'A' else 'O' end,
         split_part(coalesce(s.nome, ''), ' ', 1), coalesce(s.nome, '')
    into artigo, nome, texto
    from public.pessoas s where s.id = p.profissional_id;
  select case when c.genero = 'mulher' then 'a' else 'o' end,
         split_part(coalesce(c.nome, ''), ' ', 1)
    into cliente_artigo, cliente_nome
    from public.pessoas c where c.id = p.cliente_id;
  select min(x.dia) into proxima from public.visitas_plano x
    where x.plano_id = p.id and x.situacao = 'agendada';

  perform private.avisar_tatu(p.cliente_id, 'cliente',
    'fixo-nao-vai-' || v.id, jsonb_build_object(
      'resumo', artigo || ' ' || nome || ' não vem nesta semana',
      'texto', artigo || ' ' || nome || ' avisou que não vem na ' ||
        private.dia_longo(v.dia) || ', ' || private.dia_mes(v.dia) ||
        '. Essa visita não será cobrada.' ||
        coalesce(' A próxima é ' || private.dia_longo(proxima) || ', ' ||
          private.dia_mes(proxima) || ', às ' ||
          private.hora_curta(p.horario) || '.', '')));

  if seguidas >= 3 then
    update public.planos_fixos
      set status = 'pausado', no_proximo_periodo = null, pausado_em = now(),
          aviso_fim_pausa = false
      where id = p.id;
    delete from public.visitas_plano
      where plano_id = p.id and situacao = 'agendada';
    perform private.avisar_tatu(p.cliente_id, 'cliente',
      'fixo-pausou-' || p.id || '-' || v.id, jsonb_build_object(
        'resumo', 'Seu plano com ' || lower(artigo) || ' ' || nome ||
          ' pausou',
        'texto', 'Foram ' || seguidas || ' semanas seguidas sem visita, ' ||
          'então o plano pausou sozinho. Nada é cobrado enquanto estiver ' ||
          'pausado.',
        'link', jsonb_build_object('texto', 'Ver plano',
          'destino', 'tatu://plano/' || texto)));
    perform private.avisar_tatu(p.profissional_id, 'profissional',
      'fixo-pausou-' || p.id || '-' || v.id, jsonb_build_object(
        'resumo', 'O plano com ' || cliente_artigo || ' ' || cliente_nome ||
          ' pausou',
        'texto', 'Foram ' || seguidas || ' semanas seguidas sem visita, ' ||
          'então o plano pausou sozinho. Nada é cobrado enquanto estiver ' ||
          'pausado.'));
  elsif seguidas = 2 then
    perform private.avisar_tatu(p.cliente_id, 'cliente',
      'fixo-sem-visita-' || p.id || '-' || v.id, jsonb_build_object(
        'resumo', artigo || ' ' || nome || ' não vem há 2 semanas',
        'texto', artigo || ' ' || nome || ' não vem há 2 semanas. Quer ' ||
          'pausar ou encerrar o plano?',
        'cartao', jsonb_build_object(
          'titulo', 'Plano fixo com ' || lower(artigo) || ' ' || nome,
          'botao', 'Pausar plano',
          'link', 'tatu://plano-pausar/' || texto),
        'link', jsonb_build_object('texto', 'Encerrar plano',
          'destino', 'tatu://plano-encerrar/' || texto)));
  end if;
end $$;

-- RN-148: pausar um plano ativo vale a partir do próximo período (os
-- dois lados podem).
create function public.pausar_plano(p_plano uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.planos_fixos set no_proximo_periodo = 'pausado'
    where id = p_plano and status = 'ativo'
      and private.minha_pessoa() in (cliente_id, profissional_id);
end $$;

-- RN-148/RN-205: cancelar. Ativo: vale do próximo período. Pendente ou
-- pausado: encerra na hora.
create function public.cancelar_plano(p_plano uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.planos_fixos
    set no_proximo_periodo = 'cancelado'
    where id = p_plano and status = 'ativo'
      and eu in (cliente_id, profissional_id);
  update public.planos_fixos
    set status = 'cancelado', encerrado_em = now()
    where id = p_plano and status in ('pendente', 'pausado')
      and eu in (cliente_id, profissional_id);
end $$;

-- ---------------------------------------------------------------------
-- Leitura
-- ---------------------------------------------------------------------

-- Agora também põe os planos em dia antes de devolver, com as visitas do
-- período atual e as cobranças. (Deixa de ser "stable".)
drop function public.meus_planos();
create function public.meus_planos() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  x uuid;
begin
  for x in select id from public.planos_fixos
           where eu in (cliente_id, profissional_id)
             and status in ('ativo', 'pausado')
  loop
    perform private.avancar_plano(x);
  end loop;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
        'id', p.id,
        'sou_cliente', p.cliente_id = eu,
        'cliente', split_part(coalesce(c.nome, ''), ' ', 1),
        'cliente_genero', c.genero,
        'profissional', coalesce(s.nome, ''),
        'profissional_genero', s.genero,
        'profissao', p.profissao,
        'endereco', p.endereco,
        'frequencia', p.frequencia,
        'visitas_por_semana', p.visitas_por_semana,
        'dias', to_jsonb(p.dias),
        'horario', p.horario,
        'status', p.status,
        'valor_centavos', p.valor_centavos,
        'recusada', p.negociacao_recusada,
        'sem_acordo_em', p.sem_acordo_em,
        'cartao', case when p.cliente_id = eu then p.cartao end,
        'aceitou_termos_em', p.aceitou_termos_em,
        'ativado_em', p.ativado_em,
        'encerrado_em', p.encerrado_em,
        'inicio_periodo', p.inicio_periodo,
        'no_proximo_periodo', p.no_proximo_periodo,
        'pausado_em', p.pausado_em,
        'aviso_fim_pausa', p.aviso_fim_pausa,
        'semanas_sem_visita', p.semanas_sem_visita,
        'ultimo_nao_vou', p.ultimo_nao_vou,
        'propostas', coalesce((
          select jsonb_agg(jsonb_build_object(
              'centavos', y.centavos, 'do_cliente', y.do_cliente,
              'aceite', y.aceite) order by y.ordem)
          from public.propostas_plano y where y.plano_id = p.id
        ), '[]'::jsonb),
        'visitas', case when p.status = 'ativo' then coalesce((
          select jsonb_agg(jsonb_build_object(
              'id', v.id, 'dia', v.dia, 'situacao', v.situacao)
            order by v.dia)
          from public.visitas_plano v
          where v.plano_id = p.id and v.dia >= p.inicio_periodo
        ), '[]'::jsonb) else '[]'::jsonb end,
        'cobrancas', coalesce((
          select jsonb_agg(jsonb_build_object(
              'visitas_feitas', k.visitas_feitas,
              'total_centavos', k.total_centavos,
              'comissao_centavos', k.comissao_centavos,
              'visitas', k.visitas) order by k.em)
          from public.cobrancas_plano k where k.plano_id = p.id
        ), '[]'::jsonb)
      ) order by p.criado_em), '[]'::jsonb)
    from public.planos_fixos p
    join public.pessoas c on c.id = p.cliente_id
    join public.pessoas s on s.id = p.profissional_id
    where eu in (p.cliente_id, p.profissional_id)
  );
end $$;

revoke execute on function
  private.dia_longo(timestamptz), private.dia_mes(timestamptz),
  private.hora_curta(text), private.fim_periodo(timestamptz, text),
  private.avisar_tatu(uuid, text, text, jsonb),
  private.agendar_plano(uuid, timestamptz), private.avancar_plano(uuid)
  from public, anon, authenticated;
revoke execute on function
  public.nao_vou_visita(uuid), public.pausar_plano(uuid),
  public.cancelar_plano(uuid), public.meus_planos()
  from public, anon;
grant execute on function
  public.nao_vou_visita(uuid), public.pausar_plano(uuid),
  public.cancelar_plano(uuid), public.meus_planos()
  to authenticated;
