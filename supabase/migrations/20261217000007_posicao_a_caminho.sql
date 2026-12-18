-- #238: o cliente vê onde o profissional está enquanto ele vem
-- (RN-165/RN-166). Antes o mapa e o "chega em X min" eram inventados.
-- O profissional manda a posição a cada ~15 s só neste trecho; o cliente
-- lê só a do seu pedido, só "a caminho" (depois de chegar, some).

-- O profissional do pedido, a caminho: guarda a posição (a mesma coluna
-- do online, para não ter duas posições dele).
create or replace function public.enviar_posicao_atendimento(
  p_pedido uuid, p_lat double precision, p_lng double precision)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then raise exception 'sem_login'; end if;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  if not exists (select 1 from public.pedidos d
                 where d.id = p_pedido and d.profissional_id = eu
                   and d.situacao in ('valor_confirmado', 'a_caminho')) then
    return;
  end if;
  update public.profissionais set
    posicao = extensions.st_setsrid(
      extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    posicao_em = now()
  where pessoa_id = eu
    -- No máximo uma a cada 5 s (o app manda a cada 15 s).
    and (posicao_em is null or posicao_em < now() - interval '5 seconds');
end $$;

-- O cliente do pedido: onde está, quantos km faltam e em quantos minutos
-- chega (~25 km/h na cidade, mínimo 1 min). Nulo se não está a caminho
-- ou a posição tem mais de 2 min.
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
    'em', f.posicao_em)
  from public.pedidos d
  join public.profissionais f on f.pessoa_id = d.profissional_id
  where d.id = p_pedido
    and d.cliente_id = private.minha_pessoa()
    and d.situacao = 'a_caminho'
    and d.latitude is not null
    and f.posicao is not null
    and f.posicao_em > now() - interval '2 minutes'
$$;

revoke all on function public.enviar_posicao_atendimento(uuid, double precision, double precision) from public, anon;
grant execute on function public.enviar_posicao_atendimento(uuid, double precision, double precision) to authenticated;
revoke all on function public.onde_esta_profissional(uuid) from public, anon;
grant execute on function public.onde_esta_profissional(uuid) to authenticated;
