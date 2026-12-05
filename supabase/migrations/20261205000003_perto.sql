-- Fase 3a: posição do profissional online e quem está perto do cliente
-- (RN-10, RN-272, RN-273, RN-313, RN-314). Só números agregados: nunca a
-- posição, o nome ou a foto de um profissional (RN-272).
--
-- PROVISÓRIO: o tempo de chegada é uma conta simples pela distância do
-- mais perto (~25 km/h + 5 min). PENDENTE: distribuir o pedido e o aceite
-- único (Fase 3b).

create extension if not exists postgis with schema extensions;

alter table public.profissionais
  add column posicao extensions.geography(Point, 4326),
  add column posicao_em timestamptz,
  -- Até onde vai atender (o cliente não configura raio).
  add column raio_km smallint not null default 10 check (raio_km between 1 and 50);

-- Online só conta com posição recente: o app manda a posição a cada
-- poucos minutos enquanto está online.
create function private.online_agora(f public.profissionais) returns boolean
language sql stable set search_path = '' as $$
  select f.online and f.verificacao = 'aprovada'
     and f.posicao_em > now() - interval '15 minutes'
$$;

drop function public.ficar_online(boolean);

-- RN-10: online com a posição do aparelho; offline apaga a posição atual
-- (a última fica só para "atendem sua região").
create function public.ficar_online(
  p_online boolean,
  p_lat double precision default null,
  p_lng double precision default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  situacao_atual text;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  select verificacao into situacao_atual
    from public.profissionais where pessoa_id = eu;
  if situacao_atual is null then
    raise exception 'sem_cadastro';
  end if;
  if p_online and situacao_atual <> 'aprovada' then
    raise exception 'cadastro_em_analise';
  end if;
  if p_online and exists (select 1 from public.pessoas
                          where id = eu and situacao <> 'ativa') then
    raise exception 'conta_pausada';
  end if;
  if p_online and (p_lat is null or p_lng is null
                   or p_lat not between -90 and 90
                   or p_lng not between -180 and 180) then
    raise exception 'sem_localizacao';
  end if;
  update public.profissionais set
    online = p_online,
    posicao = case when p_online
      then extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography
      else posicao end,
    posicao_em = case when p_online then now() else posicao_em end
  where pessoa_id = eu;
end $$;

-- RN-272/RN-313/RN-314: o que há perto de um ponto, por profissão.
-- {total_ativos, total_atendem, profissoes: {Encanador: {ativos, atendem,
-- minutos, distancia}}}. "atendem" = aprovados cuja última posição cobre o
-- ponto (online ou não); "distancia" = online à distância (qualquer cidade).
create function public.perto_de_mim(p_lat double precision, p_lng double precision)
returns jsonb
language sql stable security definer set search_path = '' as $$
  with ponto as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  ),
  cobre as (
    select f.pessoa_id, x.profissao, x.modo,
           private.online_agora(f) as agora,
           case when f.posicao is null then null
                else extensions.st_distance(f.posicao, ponto.g) / 1000.0 end as km,
           f.posicao is not null
             and extensions.st_dwithin(f.posicao, ponto.g, f.raio_km * 1000.0) as no_raio
    from public.profissionais f
    join public.profissoes_do_profissional x on x.profissional_id = f.pessoa_id
    join public.pessoas p on p.id = f.pessoa_id and p.situacao = 'ativa'
    cross join ponto
    where f.verificacao = 'aprovada' and x.ativa
      and x.situacao <> 'pausada'
  ),
  por_profissao as (
    select profissao,
      count(distinct pessoa_id) filter (where agora and no_raio and modo <> 'distancia') as ativos,
      count(distinct pessoa_id) filter (where no_raio and modo <> 'distancia') as atendem,
      count(distinct pessoa_id) filter (where agora and modo <> 'local') as distancia,
      min(km) filter (where agora and no_raio and modo <> 'distancia') as km
    from cobre group by profissao
  )
  select jsonb_build_object(
    'total_ativos', (select count(distinct pessoa_id) from cobre
                     where agora and no_raio and modo <> 'distancia'),
    'total_atendem', (select count(distinct pessoa_id) from cobre
                      where no_raio and modo <> 'distancia'),
    'profissoes', coalesce((select jsonb_object_agg(profissao, jsonb_build_object(
        'ativos', ativos,
        'atendem', atendem,
        'distancia', distancia,
        'minutos', case when km is null then null else round(km * 60 / 25) + 5 end
      )) from por_profissao), '{}'::jsonb)
  )
$$;

revoke execute on function private.online_agora(public.profissionais) from public;

revoke execute on function
  public.ficar_online(boolean, double precision, double precision),
  public.perto_de_mim(double precision, double precision)
from public, anon;
grant execute on function
  public.ficar_online(boolean, double precision, double precision)
to authenticated;
-- RN-271: a Home sem conta também vê quem está perto.
grant execute on function
  public.perto_de_mim(double precision, double precision)
to authenticated, anon;
