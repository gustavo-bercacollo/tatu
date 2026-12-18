-- #238: ao mandar a posição, o profissional recebe quantos metros faltam
-- até o cliente ("Você chegou perto" era um cronômetro). Só a distância:
-- o endereço exato continua vindo só por conversa_do_pedido (RN-28).
begin;
drop function public.enviar_posicao_atendimento(uuid, double precision, double precision);
create function public.enviar_posicao_atendimento(
  p_pedido uuid, p_lat double precision, p_lng double precision)
returns integer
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
    return null;
  end if;
  update public.profissionais set
    posicao = extensions.st_setsrid(
      extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    posicao_em = now()
  where pessoa_id = eu
    -- No máximo uma a cada 5 s (o app manda a cada 15 s).
    and (posicao_em is null or posicao_em < now() - interval '5 seconds');
  return (select round(extensions.st_distance(
      extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
      extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography))
    from public.pedidos d where d.id = p_pedido and d.latitude is not null);
end $$;
revoke all on function public.enviar_posicao_atendimento(uuid, double precision, double precision) from public, anon;
grant execute on function public.enviar_posicao_atendimento(uuid, double precision, double precision) to authenticated;
commit;
