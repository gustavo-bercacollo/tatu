-- #262 (RN-37/RN-165): a rota pelas ruas, do profissional até o cliente.
-- O app do profissional busca no Google uma vez e guarda aqui; o cliente
-- lê a mesma. Assim cada atendimento paga uma rota só, e refazer tem
-- limite. Some quando ele chega (RN-166).
create table public.rotas_do_pedido (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  linha text not null check (char_length(linha) between 2 and 30000),
  metros integer not null check (metros >= 0),
  segundos integer not null check (segundos >= 0),
  versao smallint not null default 1 check (versao between 1 and 10),
  em timestamptz not null default now()
);
-- Só pelas funções abaixo.
alter table public.rotas_do_pedido enable row level security;
revoke all on public.rotas_do_pedido from anon, authenticated;

-- O profissional do pedido, indo: guarda a rota nova. Devolve a versão;
-- nulo = não vale mais (já chegou, ou passou das 10).
create function public.guardar_rota(
  p_pedido uuid, p_linha text, p_metros integer, p_segundos integer)
returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v integer;
begin
  if not exists (select 1 from public.pedidos d
                 where d.id = p_pedido
                   and d.profissional_id = private.minha_pessoa()
                   and d.modo = 'local'
                   and d.situacao in ('valor_confirmado', 'a_caminho')) then
    return null;
  end if;
  insert into public.rotas_do_pedido as r (pedido_id, linha, metros, segundos)
    values (p_pedido, p_linha, p_metros, p_segundos)
  on conflict (pedido_id) do update set
    linha = excluded.linha, metros = excluded.metros,
    segundos = excluded.segundos, versao = r.versao + 1, em = now()
    where r.versao < 10
  returning r.versao into v;
  return v;
end $$;

-- Os dois lados leem a rota, só enquanto ele vem.
create function public.rota_do_pedido(p_pedido uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('linha', r.linha, 'metros', r.metros,
    'segundos', r.segundos, 'versao', r.versao)
  from public.rotas_do_pedido r
  join public.pedidos d on d.id = r.pedido_id
  where r.pedido_id = p_pedido
    and private.minha_pessoa() in (d.cliente_id, d.profissional_id)
    and d.situacao in ('valor_confirmado', 'a_caminho')
$$;

-- Chegou, cancelou ou acabou: a rota sai.
create function private.apagar_rota() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.rotas_do_pedido where pedido_id = new.id;
  return null;
end $$;
create trigger apagar_rota after update of situacao on public.pedidos
  for each row
  when (old.situacao in ('valor_confirmado', 'a_caminho')
        and new.situacao not in ('valor_confirmado', 'a_caminho'))
  execute function private.apagar_rota();

-- O cliente sabe, junto da posição, qual é a versão da rota.
create or replace function public.onde_esta_profissional(p_pedido uuid)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'lat', extensions.st_y(f.posicao::extensions.geometry),
    'lng', extensions.st_x(f.posicao::extensions.geometry),
    'km', round((extensions.st_distance(f.posicao,
            extensions.st_setsrid(extensions.st_makepoint(
              d.longitude, d.latitude), 4326)::extensions.geography)
            / 1000)::numeric, 1),
    'minutos', greatest(1, ceil(extensions.st_distance(f.posicao,
            extensions.st_setsrid(extensions.st_makepoint(
              d.longitude, d.latitude), 4326)::extensions.geography)
            / 1000 / 25 * 60)),
    'em', f.posicao_em,
    'rota_versao', r.versao)
  from public.pedidos d
  join public.profissionais f on f.pessoa_id = d.profissional_id
  left join public.rotas_do_pedido r on r.pedido_id = d.id
  where d.id = p_pedido
    and d.cliente_id = private.minha_pessoa()
    and d.situacao = 'a_caminho'
    and d.latitude is not null
    and f.posicao is not null
    and f.posicao_em > now() - interval '2 minutes'
$$;

revoke all on function public.guardar_rota(uuid, text, integer, integer) from public, anon;
grant execute on function public.guardar_rota(uuid, text, integer, integer) to authenticated;
revoke all on function public.rota_do_pedido(uuid) from public, anon;
grant execute on function public.rota_do_pedido(uuid) to authenticated;

-- Custo zero: o Google dá 10.000 rotas grátis por mês. O app só pergunta
-- ao Google se o servidor deixar, e o servidor para em 300 por dia
-- (no máximo 9.300 por mês). Passou disso, o mapa segue sem a linha.
insert into public.configuracoes (chave, valor, sobre) values
  ('rotas_dia_total', 300,
   'Rotas do Google por dia, no app inteiro (grátis: 10.000 por mês). 0 desliga.');

create table private.rotas_por_dia (
  dia date primary key,
  quantas integer not null default 0
);
alter table private.rotas_por_dia enable row level security;

create function public.pode_buscar_rota(p_pedido uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  limite integer := coalesce((select valor from public.configuracoes
                              where chave = 'rotas_dia_total'), 0);
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
begin
  if limite <= 0 or not exists (
    select 1 from public.pedidos d
    where d.id = p_pedido and d.profissional_id = private.minha_pessoa()
      and d.modo = 'local'
      and d.situacao in ('valor_confirmado', 'a_caminho')) then
    return false;
  end if;
  if exists (select 1 from public.rotas_do_pedido r
             where r.pedido_id = p_pedido and r.versao >= 10) then
    return false;
  end if;
  insert into private.rotas_por_dia as t (dia, quantas) values (hoje, 1)
    on conflict (dia) do update set quantas = t.quantas + 1
    where t.quantas < limite;
  return found;
end $$;
revoke all on function public.pode_buscar_rota(uuid) from public, anon;
grant execute on function public.pode_buscar_rota(uuid) to authenticated;
