-- 08/12/2026 (issue #94, parte 3 de 3 da #84): o retorno pelo servidor
-- (RN-184, RN-213, RN-214, RN-263, RN-264, RN-188).
-- O cliente pede o retorno de um serviço; o profissional responde em 48
-- horas (Volto e arrumo, Devolvo o dinheiro ou Não concordo). Na volta, o
-- cliente marca até 3 horários (dia + período) e o profissional escolhe
-- um, com a hora. Cada lado remarca uma vez, até 12 horas antes.
-- Os prazos que dependem só do tempo fecham sozinhos na consulta
-- `meus_retornos` (como o app faz em `conferirPrazos`).
-- Fica de fora: a volta em si (a caminho, código na porta, feito,
-- "Resolveu?"), a decisão do Tatu (#85), a devolução de verdade (#89) e
-- as fotos (por enquanto só a data e a hora de cada uma).

create table public.retornos (
  id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null unique references public.pedidos (id)
    on delete cascade,                                 -- RN-184: um por serviço
  cliente_id uuid not null references public.pessoas (id) on delete cascade,
  profissional_id uuid not null references public.pessoas (id)
    on delete cascade,
  descricao text not null check (char_length(descricao) between 1 and 1000),
  motivo text check (char_length(motivo) <= 80),
  fotos jsonb not null default '[]'::jsonb             -- datas das fotos
    check (jsonb_typeof(fotos) = 'array' and jsonb_array_length(fotos) <= 10),
  retido boolean not null,                             -- RN-46
  valor_centavos int not null default 0,               -- RN-192
  situacao text not null default 'aguardando' check (situacao in (
    'aguardando', 'aceito', 'dinheiro_pedido', 'devolvido', 'em_mediacao',
    'resolvido_automatico', 'encerrado')),
  falha text check (falha in (
    'nao_respondeu', 'nao_marcou', 'sem_horario_que_sirva')),
  contou_falta boolean not null default true,
  pedido_em timestamptz not null default now(),
  aceito_em timestamptz,
  dinheiro_pedido_em timestamptz,
  explicacao text check (char_length(explicacao) <= 1000),
  mediacao_desde timestamptz,
  decidido_em timestamptz,
  -- RN-213: [{"dia": "2026-12-10", "periodo": "manha"}], até 3.
  horarios jsonb not null default '[]'::jsonb
    check (jsonb_typeof(horarios) = 'array' and jsonb_array_length(horarios) <= 3),
  urgente boolean not null default false,
  marcado_para timestamptz,
  -- RN-214
  remarcou_cliente boolean not null default false,
  remarcou_profissional boolean not null default false,
  remarcacao jsonb,                 -- {"do_cliente", "dia", "periodo"}
  historico text[] not null default '{}',
  check (cliente_id <> profissional_id)
);
create index on public.retornos (cliente_id);
create index on public.retornos (profissional_id);
alter table public.retornos enable row level security;

-- ---------------------------------------------------------------------
-- Ajudantes
-- ---------------------------------------------------------------------

-- RN-213: períodos do dia (início e fim, em horas).
create function private.periodo_inicio(p text) returns int
language sql immutable set search_path = '' as $$
  select case p when 'manha' then 8 when 'tarde' then 12
                when 'noite' then 18 end
$$;
create function private.periodo_fim(p text) returns int
language sql immutable set search_path = '' as $$
  select case p when 'manha' then 12 when 'tarde' then 18
                when 'noite' then 21 end
$$;

-- Um dia (data) na hora [h], no horário de Brasília.
create function private.no_dia(d date, h int) returns timestamptz
language sql stable set search_path = '' as $$
  select (d::timestamp + make_interval(hours => h))
         at time zone 'America/Sao_Paulo'
$$;

-- RN-213: último instante para o retorno (7 dias depois do pedido, até o
-- fim do dia).
create function private.marcar_ate(p_pedido_em timestamptz)
returns timestamptz
language sql stable set search_path = '' as $$
  select (((p_pedido_em at time zone 'America/Sao_Paulo')::date + 7)::timestamp
          + interval '23 hours 59 minutes') at time zone 'America/Sao_Paulo'
$$;

-- O retorno, se [eu] for o lado [p_papel] ('cliente' ou 'profissional').
create function private.meu_retorno(p_retorno uuid, p_papel text)
returns public.retornos
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
  eu uuid := private.minha_pessoa();
begin
  select * into r from public.retornos where id = p_retorno for update;
  if r.id is null
     or (p_papel = 'cliente' and r.cliente_id is distinct from eu)
     or (p_papel = 'profissional' and r.profissional_id is distinct from eu)
     or (p_papel = 'qualquer' and eu not in (r.cliente_id, r.profissional_id))
  then
    raise exception 'retorno_nao_encontrado';
  end if;
  return r;
end $$;

-- "sexta, 11 dez, 9h"
create function private.quando_curto(t timestamptz) returns text
language sql stable set search_path = '' as $$
  select private.dia_longo(t) || ', ' || private.dia_mes(t) || ', ' ||
    extract(hour from t at time zone 'America/Sao_Paulo')::int || 'h' ||
    case when extract(minute from t at time zone 'America/Sao_Paulo') = 0
      then '' else lpad(extract(minute from t at time zone
        'America/Sao_Paulo')::int::text, 2, '0') end
$$;

-- ---------------------------------------------------------------------
-- Cliente
-- ---------------------------------------------------------------------

-- RN-45/RN-184/RN-262: o cliente pede o retorno (serviço concluído, ou
-- "Algo errado" antes de confirmar). Devolve o id.
create function public.pedir_retorno(
  p_pedido uuid, p_descricao text, p_motivo text, p_fotos jsonb
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
  valor int;
  novo uuid;
begin
  select * into d from public.pedidos where id = p_pedido;
  if d.id is null or d.cliente_id is distinct from eu
     or d.profissional_id is null
     or d.situacao not in ('concluido', 'aguardando_confirmacao') then
    raise exception 'pedido_nao_encontrado';
  end if;
  if exists (select 1 from public.retornos where pedido_id = p_pedido) then
    raise exception 'retorno_ja_pedido';
  end if;
  select x.servico_centavos into valor from public.propostas x
    where x.pedido_id = d.id and x.situacao = 'confirmada'
    order by x.criada_em desc limit 1;
  insert into public.retornos (
    pedido_id, cliente_id, profissional_id, descricao, motivo, fotos,
    retido, valor_centavos)
  values (d.id, d.cliente_id, d.profissional_id, trim(p_descricao),
    nullif(trim(coalesce(p_motivo, '')), ''),
    coalesce(p_fotos, '[]'::jsonb),
    -- RN-46: nas primeiras 24 horas o valor continua retido.
    d.concluido_em is null or now() < d.concluido_em + interval '24 hours',
    coalesce(valor, 0))
  returning id into novo;
  return novo;
end $$;

-- RN-264: o cliente marca até 3 horários (dia + período).
create function public.marcar_horarios_retorno(
  p_retorno uuid, p_horarios jsonb, p_urgente boolean
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'cliente');
  h jsonb;
  texto text := '';
begin
  if r.situacao <> 'aceito' or r.marcado_para is not null then
    raise exception 'retorno_sem_marcacao';
  end if;
  if jsonb_typeof(p_horarios) <> 'array'
     or jsonb_array_length(p_horarios) not between 1 and 3 then
    raise exception 'horarios_invalidos';
  end if;
  for h in select * from jsonb_array_elements(p_horarios) loop
    if private.periodo_inicio(h->>'periodo') is null
       or private.no_dia((h->>'dia')::date,
            private.periodo_inicio(h->>'periodo'))
          > private.marcar_ate(r.pedido_em) then
      raise exception 'horarios_invalidos';
    end if;
    texto := texto || case when texto = '' then '' else ', ' end ||
      left(private.dia_longo(private.no_dia((h->>'dia')::date, 12)), 3) ||
      ' ' || case h->>'periodo' when 'manha' then 'de manhã'
               when 'tarde' then 'à tarde' else 'à noite' end;
  end loop;
  update public.retornos
    set horarios = p_horarios, urgente = coalesce(p_urgente, false),
        historico = historico || ('Cliente marcou: ' || texto)
    where id = r.id;
end $$;

-- RN-264: "Prefiro o dinheiro de volta".
create function public.preferir_dinheiro_retorno(p_retorno uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'cliente');
begin
  if r.situacao <> 'aceito' or r.marcado_para is not null then
    raise exception 'retorno_sem_marcacao';
  end if;
  update public.retornos
    set situacao = 'dinheiro_pedido', dinheiro_pedido_em = now()
    where id = r.id;
end $$;

-- ---------------------------------------------------------------------
-- Profissional
-- ---------------------------------------------------------------------

-- RN-263: 'volto' (Volto e arrumo), 'devolvo' (Devolvo o dinheiro) ou
-- 'nao_concordo' (com explicação; vai para a decisão do Tatu, #85).
create function public.responder_retorno(
  p_retorno uuid, p_resposta text, p_explicacao text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'profissional');
begin
  if p_resposta = 'volto' and r.situacao = 'aguardando' then
    update public.retornos
      set situacao = 'aceito', aceito_em = now(), horarios = '[]'::jsonb
      where id = r.id;
  elsif p_resposta = 'devolvo'
        and r.situacao in ('aguardando', 'dinheiro_pedido') then
    update public.retornos
      set situacao = 'devolvido', decidido_em = null where id = r.id;
  elsif p_resposta = 'nao_concordo'
        and r.situacao in ('aguardando', 'dinheiro_pedido')
        and coalesce(trim(p_explicacao), '') <> '' then
    update public.retornos
      set situacao = 'em_mediacao', mediacao_desde = now(),
          explicacao = trim(p_explicacao)
      where id = r.id;
  else
    raise exception 'resposta_invalida';
  end if;
end $$;

-- RN-264: escolhe um dos horários do cliente, com a hora.
create function public.aceitar_horario_retorno(
  p_retorno uuid, p_quando timestamptz
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'profissional');
  hora int := extract(hour from p_quando at time zone 'America/Sao_Paulo');
  dia date := (p_quando at time zone 'America/Sao_Paulo')::date;
begin
  if r.situacao <> 'aceito' or r.marcado_para is not null then
    raise exception 'retorno_sem_marcacao';
  end if;
  if p_quando > private.marcar_ate(r.pedido_em) or p_quando < now()
     or not exists (
       select 1 from jsonb_array_elements(r.horarios) h
       where (h->>'dia')::date = dia
         and hora >= private.periodo_inicio(h->>'periodo')
         and hora < private.periodo_fim(h->>'periodo')) then
    raise exception 'horario_invalido';
  end if;
  update public.retornos
    set marcado_para = p_quando,
        historico = historico ||
          ('Profissional marcou: ' || private.quando_curto(p_quando))
    where id = r.id;
end $$;

-- RN-264: nenhum horário serve: devolução, sem falta.
create function public.nenhum_horario_retorno(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'profissional');
begin
  if r.situacao <> 'aceito' or r.marcado_para is not null
     or jsonb_array_length(r.horarios) = 0 then
    raise exception 'retorno_sem_marcacao';
  end if;
  update public.retornos
    set situacao = 'resolvido_automatico', falha = 'sem_horario_que_sirva',
        contou_falta = false, decidido_em = now()
    where id = r.id;
end $$;

-- ---------------------------------------------------------------------
-- Remarcar (RN-214): uma vez cada lado, até 12 horas antes. Quem pede
-- escolhe o dia e o período; o outro escolhe a hora.
-- ---------------------------------------------------------------------

create function public.pedir_remarcar_retorno(
  p_retorno uuid, p_dia date, p_periodo text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'qualquer');
  cliente boolean := r.cliente_id = private.minha_pessoa();
begin
  if r.situacao <> 'aceito' or r.marcado_para is null
     or r.remarcacao is not null
     or (cliente and r.remarcou_cliente)
     or (not cliente and r.remarcou_profissional)
     or now() > r.marcado_para - interval '12 hours' then
    raise exception 'nao_pode_remarcar';
  end if;
  if private.periodo_inicio(p_periodo) is null
     or private.no_dia(p_dia, private.periodo_inicio(p_periodo))
        > private.marcar_ate(r.pedido_em)
     or private.no_dia(p_dia, private.periodo_inicio(p_periodo)) <= now() then
    raise exception 'horario_invalido';
  end if;
  update public.retornos
    set remarcacao = jsonb_build_object(
          'do_cliente', cliente, 'dia', p_dia, 'periodo', p_periodo),
        remarcou_cliente = remarcou_cliente or cliente,
        remarcou_profissional = remarcou_profissional or not cliente
    where id = r.id;
end $$;

create function public.confirmar_remarcar_retorno(
  p_retorno uuid, p_hora int
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos := private.meu_retorno(p_retorno, 'qualquer');
  cliente boolean := r.cliente_id = private.minha_pessoa();
  quando timestamptz;
begin
  if r.remarcacao is null or (r.remarcacao->>'do_cliente')::boolean = cliente
     or p_hora < private.periodo_inicio(r.remarcacao->>'periodo')
     or p_hora >= private.periodo_fim(r.remarcacao->>'periodo') then
    raise exception 'nao_pode_confirmar';
  end if;
  quando := private.no_dia((r.remarcacao->>'dia')::date, p_hora);
  update public.retornos
    set marcado_para = quando, remarcacao = null,
        historico = historico || ('Remarcado: ' || private.quando_curto(quando))
    where id = r.id;
end $$;

-- ---------------------------------------------------------------------
-- Leitura
-- ---------------------------------------------------------------------

-- RN-188/RN-263/RN-264: fecha o que venceu só pelo tempo.
create function private.conferir_prazos_retorno(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
begin
  select * into r from public.retornos where id = p_retorno for update;
  if (r.situacao = 'aguardando' and now() > r.pedido_em + interval '48 hours')
     or (r.situacao = 'dinheiro_pedido'
         and now() > r.dinheiro_pedido_em + interval '48 hours') then
    update public.retornos
      set situacao = 'resolvido_automatico', falha = 'nao_respondeu',
          decidido_em = now()
      where id = r.id;
  elsif r.situacao = 'aceito' and r.marcado_para is null
        and jsonb_array_length(r.horarios) = 0
        and now() > r.aceito_em + interval '48 hours' then
    -- RN-264: o cliente não marcou: fecha, valor do profissional.
    update public.retornos set situacao = 'encerrado' where id = r.id;
  elsif r.situacao = 'aceito' and r.marcado_para is null
        and jsonb_array_length(r.horarios) > 0
        and now() > private.marcar_ate(r.pedido_em) then
    update public.retornos
      set situacao = 'resolvido_automatico', falha = 'nao_marcou',
          decidido_em = now()
      where id = r.id;
  end if;
end $$;

create function public.meus_retornos() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  x uuid;
begin
  for x in select id from public.retornos
           where eu in (cliente_id, profissional_id)
             and situacao in ('aguardando', 'aceito', 'dinheiro_pedido')
  loop
    perform private.conferir_prazos_retorno(x);
  end loop;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
        'id', r.id,
        'pedido_id', r.pedido_id,
        'sou_cliente', r.cliente_id = eu,
        'profissao', d.profissao,
        'descricao_servico', d.descricao,
        'concluido_em', d.concluido_em,
        'profissional', coalesce(s.nome, ''),
        'profissional_genero', s.genero,
        'cliente', split_part(coalesce(c.nome, ''), ' ', 1),
        'cliente_genero', c.genero,
        'valor_centavos', r.valor_centavos,
        'descricao', r.descricao,
        'motivo', r.motivo,
        'fotos', r.fotos,
        'retido', r.retido,
        'situacao', r.situacao,
        'falha', r.falha,
        'contou_falta', r.contou_falta,
        'pedido_em', r.pedido_em,
        'aceito_em', r.aceito_em,
        'dinheiro_pedido_em', r.dinheiro_pedido_em,
        'explicacao', r.explicacao,
        'mediacao_desde', r.mediacao_desde,
        'decidido_em', r.decidido_em,
        'horarios', r.horarios,
        'urgente', r.urgente,
        'marcado_para', r.marcado_para,
        'remarcou_cliente', r.remarcou_cliente,
        'remarcou_profissional', r.remarcou_profissional,
        'remarcacao', r.remarcacao,
        'historico', to_jsonb(r.historico)
      ) order by r.pedido_em), '[]'::jsonb)
    from public.retornos r
    join public.pedidos d on d.id = r.pedido_id
    join public.pessoas c on c.id = r.cliente_id
    join public.pessoas s on s.id = r.profissional_id
    where eu in (r.cliente_id, r.profissional_id)
  );
end $$;

revoke execute on function
  private.periodo_inicio(text), private.periodo_fim(text),
  private.no_dia(date, int), private.marcar_ate(timestamptz),
  private.meu_retorno(uuid, text), private.quando_curto(timestamptz),
  private.conferir_prazos_retorno(uuid)
  from public, anon, authenticated;
revoke execute on function
  public.pedir_retorno(uuid, text, text, jsonb),
  public.marcar_horarios_retorno(uuid, jsonb, boolean),
  public.preferir_dinheiro_retorno(uuid),
  public.responder_retorno(uuid, text, text),
  public.aceitar_horario_retorno(uuid, timestamptz),
  public.nenhum_horario_retorno(uuid),
  public.pedir_remarcar_retorno(uuid, date, text),
  public.confirmar_remarcar_retorno(uuid, int),
  public.meus_retornos()
  from public, anon;
grant execute on function
  public.pedir_retorno(uuid, text, text, jsonb),
  public.marcar_horarios_retorno(uuid, jsonb, boolean),
  public.preferir_dinheiro_retorno(uuid),
  public.responder_retorno(uuid, text, text),
  public.aceitar_horario_retorno(uuid, timestamptz),
  public.nenhum_horario_retorno(uuid),
  public.pedir_remarcar_retorno(uuid, date, text),
  public.confirmar_remarcar_retorno(uuid, int),
  public.meus_retornos()
  to authenticated;
