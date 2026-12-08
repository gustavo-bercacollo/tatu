-- 08/12/2026 (issue #92, parte 1 de 3 da #84): plano fixo pelo servidor,
-- do pedido até a confirmação (RN-144, RN-210, RN-211, RN-238).
-- O cliente pede o plano a partir de um serviço concluído com o
-- profissional; o profissional manda o valor por visita; o cliente pede
-- outro (1 vez), o profissional aceita ou manda o último; o cliente
-- confirma ou recusa (sem acordo). Agenda, visitas, pausa e cobrança
-- ficam para a parte 2 (#93); a cobrança, para os pagamentos (#89).

create table public.planos_fixos (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references public.pessoas (id) on delete cascade,
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  pedido_id uuid references public.pedidos (id) on delete set null,
  endereco text not null default '',
  profissao text not null default '',
  frequencia text not null check (frequencia in ('semanal', 'mensal')),
  visitas_por_semana int not null check (visitas_por_semana between 1 and 2),
  dias int[] not null,
  horario text not null check (horario ~ '^[0-9]{1,2}:[0-9]{2}$'),
  status text not null default 'pendente'
    check (status in ('pendente', 'ativo', 'pausado', 'cancelado')),
  valor_centavos int,                      -- na mesa (pendente) ou combinado
  negociacao_recusada boolean not null default false,
  sem_acordo_em timestamptz,               -- RN-238
  cartao text,
  aceitou_termos_em timestamptz,           -- RN-149
  ativado_em timestamptz,
  encerrado_em timestamptz,
  criado_em timestamptz not null default now(),
  check (cliente_id <> profissional_id),
  check (cardinality(dias) = visitas_por_semana
         and dias <@ array[1, 2, 3, 4, 5, 6, 7])
);
create index on public.planos_fixos (cliente_id);
create index on public.planos_fixos (profissional_id);

-- RN-210: as propostas de valor por visita, na ordem.
create table public.propostas_plano (
  id uuid primary key default gen_random_uuid(),
  ordem bigint generated always as identity,  -- a ordem em que chegaram
  plano_id uuid not null references public.planos_fixos (id) on delete cascade,
  centavos int not null check (centavos > 0),
  do_cliente boolean not null,
  aceite boolean not null default false,   -- o profissional aceitou o do cliente
  em timestamptz not null default now()
);
create index on public.propostas_plano (plano_id, ordem);

-- Só pelas funções abaixo.
alter table public.planos_fixos enable row level security;
alter table public.propostas_plano enable row level security;

-- Plano pendente em que a pessoa logada tem o papel pedido. Trava a linha.
create function private.plano_pendente(p_plano uuid, p_papel text)
returns public.planos_fixos
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p public.planos_fixos;
begin
  select * into p from public.planos_fixos where id = p_plano for update;
  if p.id is null
     or (p_papel = 'cliente' and p.cliente_id is distinct from eu)
     or (p_papel = 'profissional' and p.profissional_id is distinct from eu)
  then
    raise exception 'plano_nao_encontrado';
  end if;
  if p.status <> 'pendente' or p.negociacao_recusada then
    raise exception 'plano_encerrado';
  end if;
  return p;
end $$;

-- Situação da negociação: quantas propostas (sem contar o aceite), a
-- última e de quem foi.
create function private.ultima_proposta(p_plano uuid)
returns public.propostas_plano
language sql stable security definer set search_path = '' as $$
  select * from public.propostas_plano where plano_id = p_plano
  order by ordem desc limit 1
$$;

create function private.numero_propostas(p_plano uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.propostas_plano
  where plano_id = p_plano and not aceite
$$;

-- RN-144/RN-211: o cliente pede o plano, a partir de um serviço
-- concluído com o profissional. Devolve o id do plano.
create function public.pedir_plano(
  p_pedido uuid, p_frequencia text, p_visitas_por_semana int,
  p_dias int[], p_horario text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
  rua text;
  novo uuid;
begin
  select * into d from public.pedidos where id = p_pedido;
  if d.id is null or d.cliente_id is distinct from eu
     or d.profissional_id is null or d.situacao <> 'concluido' then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- Um plano por vez com a mesma pessoa.
  if exists (select 1 from public.planos_fixos
             where cliente_id = eu and profissional_id = d.profissional_id
               and status <> 'cancelado') then
    raise exception 'plano_ja_existe';
  end if;
  -- RN-238: depois de "Sem acordo", nova proposta só depois de 7 dias.
  if exists (select 1 from public.planos_fixos
             where cliente_id = eu and profissional_id = d.profissional_id
               and sem_acordo_em > now() - interval '7 days') then
    raise exception 'proposta_recente';
  end if;
  select e.rua into rua from public.enderecos_do_pedido e
    where e.pedido_id = d.id;
  insert into public.planos_fixos (
    cliente_id, profissional_id, pedido_id, endereco, profissao,
    frequencia, visitas_por_semana, dias, horario)
  values (
    eu, d.profissional_id, d.id, coalesce(rua, d.bairro, ''), d.profissao,
    p_frequencia, p_visitas_por_semana,
    (select array_agg(x order by x) from unnest(p_dias) x), p_horario)
  returning id into novo;
  return novo;
end $$;

-- RN-210: o profissional manda o valor (1ª proposta) ou o último (3ª,
-- depois do pedido do cliente).
create function public.enviar_valor_plano(p_plano uuid, p_centavos int)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos := private.plano_pendente(p_plano, 'profissional');
  u public.propostas_plano := private.ultima_proposta(p_plano);
begin
  if p_centavos is null or p_centavos <= 0 then
    raise exception 'valor_invalido';
  end if;
  -- A vez é do profissional: sem proposta ou a última foi do cliente.
  if u.id is not null and not u.do_cliente then
    raise exception 'nao_e_sua_vez';
  end if;
  if private.numero_propostas(p_plano) >= 3 then
    raise exception 'limite_de_propostas';
  end if;
  insert into public.propostas_plano (plano_id, centavos, do_cliente)
    values (p_plano, p_centavos, false);
  update public.planos_fixos set valor_centavos = p_centavos where id = p_plano;
end $$;

-- RN-210: o cliente pede outro valor (só depois da 1ª proposta).
create function public.pedir_outro_valor_plano(p_plano uuid, p_centavos int)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos := private.plano_pendente(p_plano, 'cliente');
  u public.propostas_plano := private.ultima_proposta(p_plano);
begin
  if p_centavos is null or p_centavos <= 0 then
    raise exception 'valor_invalido';
  end if;
  if u.id is null or u.do_cliente or u.aceite
     or private.numero_propostas(p_plano) >= 3 then
    raise exception 'nao_e_sua_vez';
  end if;
  insert into public.propostas_plano (plano_id, centavos, do_cliente)
    values (p_plano, p_centavos, true);
  update public.planos_fixos set valor_centavos = p_centavos where id = p_plano;
end $$;

-- RN-210: o profissional aceita o valor que o cliente pediu; falta o
-- cliente confirmar.
create function public.aceitar_valor_do_cliente_plano(p_plano uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos := private.plano_pendente(p_plano, 'profissional');
  u public.propostas_plano := private.ultima_proposta(p_plano);
begin
  if u.id is null or not u.do_cliente then
    raise exception 'nao_e_sua_vez';
  end if;
  insert into public.propostas_plano (plano_id, centavos, do_cliente, aceite)
    values (p_plano, u.centavos, false, true);
end $$;

-- RN-210/RN-238: o cliente recusa a última proposta: sem acordo, o plano
-- não começa.
create function public.recusar_valor_plano(p_plano uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos := private.plano_pendente(p_plano, 'cliente');
  u public.propostas_plano := private.ultima_proposta(p_plano);
begin
  if u.id is null or u.do_cliente then
    raise exception 'nao_e_sua_vez';
  end if;
  update public.planos_fixos
    set negociacao_recusada = true, sem_acordo_em = now(),
        status = 'cancelado', encerrado_em = now()
    where id = p_plano;
end $$;

-- RN-144/RN-149: o cliente confirma o valor na mesa; o plano fica ativo.
create function public.confirmar_plano(p_plano uuid, p_cartao text)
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
end $$;

-- RN-148/RN-205: cancelar um plano ainda pendente (qualquer dos dois)
-- encerra na hora. Plano ativo: parte 2 (#93).
create function public.cancelar_plano_pendente(p_plano uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.planos_fixos
    set status = 'cancelado', encerrado_em = now()
    where id = p_plano and status = 'pendente'
      and eu in (cliente_id, profissional_id);
end $$;

-- Os planos da pessoa logada (como cliente ou profissional), com o nome
-- do outro lado do jeito que o app mostra: o cliente vê o nome do
-- profissional; o profissional vê o primeiro nome do cliente.
create function public.meus_planos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', p.id,
      'sou_cliente', p.cliente_id = private.minha_pessoa(),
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
      'cartao', case when p.cliente_id = private.minha_pessoa()
                     then p.cartao end,
      'aceitou_termos_em', p.aceitou_termos_em,
      'ativado_em', p.ativado_em,
      'encerrado_em', p.encerrado_em,
      'propostas', coalesce((
        select jsonb_agg(jsonb_build_object(
            'centavos', x.centavos, 'do_cliente', x.do_cliente,
            'aceite', x.aceite) order by x.ordem)
        from public.propostas_plano x where x.plano_id = p.id
      ), '[]'::jsonb)
    ) order by p.criado_em), '[]'::jsonb)
  from public.planos_fixos p
  join public.pessoas c on c.id = p.cliente_id
  join public.pessoas s on s.id = p.profissional_id
  where private.minha_pessoa() in (p.cliente_id, p.profissional_id)
$$;

revoke execute on function
  private.plano_pendente(uuid, text), private.ultima_proposta(uuid),
  private.numero_propostas(uuid)
  from public, anon, authenticated;
revoke execute on function
  public.pedir_plano(uuid, text, int, int[], text),
  public.enviar_valor_plano(uuid, int),
  public.pedir_outro_valor_plano(uuid, int),
  public.aceitar_valor_do_cliente_plano(uuid),
  public.recusar_valor_plano(uuid),
  public.confirmar_plano(uuid, text),
  public.cancelar_plano_pendente(uuid),
  public.meus_planos()
  from public, anon;
grant execute on function
  public.pedir_plano(uuid, text, int, int[], text),
  public.enviar_valor_plano(uuid, int),
  public.pedir_outro_valor_plano(uuid, int),
  public.aceitar_valor_do_cliente_plano(uuid),
  public.recusar_valor_plano(uuid),
  public.confirmar_plano(uuid, text),
  public.cancelar_plano_pendente(uuid),
  public.meus_planos()
  to authenticated;
