-- #116 · RN-165: "está chegando" (menos de 2 minutos) também com o app do
-- cliente fechado. Sai uma vez por pedido, junto da posição do profissional.
begin;

alter table public.pedidos
  -- RN-165: o aviso de "está chegando" já saiu.
  add column aviso_chegando_em timestamptz;

-- p_segundos: o que falta pela rota, contado no app do profissional (a mesma
-- conta que o cliente vê). Sem rota ou no app antigo vem nulo: vale a linha
-- reta a 25 km/h, como em onde_esta_profissional.
drop function public.enviar_posicao_atendimento(uuid, double precision, double precision);
create function public.enviar_posicao_atendimento(
  p_pedido uuid, p_lat double precision, p_lng double precision,
  p_segundos integer default null)
returns integer
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  metros integer;
  cliente uuid;
begin
  if eu is null then raise exception 'sem_login'; end if;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  if not exists (select 1 from public.pedidos d
                 where d.id = p_pedido and d.profissional_id = eu
                   and (d.situacao in ('valor_confirmado', 'a_caminho')
                        or private.retorno_a_caminho(d.id))) then
    return null;
  end if;
  update public.profissionais set
    posicao = extensions.st_setsrid(
      extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    posicao_em = now()
  where pessoa_id = eu
    -- No máximo uma a cada 5 s (o app manda a cada 15 s).
    and (posicao_em is null or posicao_em < now() - interval '5 seconds');
  metros := (select round(extensions.st_distance(
      extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
      extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography))
    from public.pedidos d where d.id = p_pedido and d.latitude is not null);

  if coalesce(p_segundos, metros * 3.6 / 25) < 120 then
    update public.pedidos set aviso_chegando_em = now()
      where id = p_pedido and situacao = 'a_caminho' and aviso_chegando_em is null
      returning cliente_id into cliente;
    if cliente is not null then
      perform private.avisar(cliente, 'cliente', 'caminho',
        private.com_artigo(eu) || ' está chegando',
        'Menos de 2 minutos. Deixe o código à mão.',
        jsonb_build_object('tela', 'pedido', 'pedido', p_pedido), 300);
    end if;
  end if;
  return metros;
end $$;
revoke all on function public.enviar_posicao_atendimento(uuid, double precision, double precision, integer) from public, anon;
grant execute on function public.enviar_posicao_atendimento(uuid, double precision, double precision, integer) to authenticated;

commit;
notify pgrst, 'reload schema';
