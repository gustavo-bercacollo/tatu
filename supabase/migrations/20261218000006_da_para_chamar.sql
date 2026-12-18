-- RN-176 (issue #270): "Chamar o koko" só se der agora. Antes, o app
-- inventava "Online · ~15 min" (ou "Offline" depois de reabrir).
create function public.da_para_chamar(
  p_conversa uuid, p_lat double precision, p_lng double precision
) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'situacao', case
      when s.situacao <> 'ativa' or not coalesce(private.recebe_chamados(f), false)
        then 'offline'
      when private.ocupado(f.pessoa_id) then 'ocupado'
      when m.metros > least(f.raio_km * 1000.0, private.raio_maximo()) then 'longe'
      else 'online' end,
    'km', round((m.metros / 1000.0)::numeric, 1))
  from public.conversas c
  join public.profissionais f on f.pessoa_id = c.profissional_id
  join public.pessoas s on s.id = f.pessoa_id
  cross join lateral (select case when p_lat is not null and p_lng is not null then
    extensions.st_distance(f.posicao, extensions.st_setsrid(
      extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography)
    end as metros) m
  where c.id = p_conversa and c.cliente_id = private.minha_pessoa()
$$;
revoke execute on function public.da_para_chamar(uuid, double precision,
  double precision) from public, anon;
grant execute on function public.da_para_chamar(uuid, double precision,
  double precision) to authenticated;

notify pgrst, 'reload schema';
