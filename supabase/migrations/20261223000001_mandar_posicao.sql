-- 23/12/2026 (issue #330, RN-10): mandar a posição não liga ninguém. O app
-- usava `ficar_online(true, …)` também para a posição de tempos em tempos:
-- uma que saísse depois do "Ficar offline" (neste ou em outro aparelho)
-- religava o profissional.
--
-- Devolve se o profissional está online. Falso = o app mostra offline.
-- `ficar_online` continua igual: o APK antigo não muda.
begin;

create function public.mandar_posicao(
  p_lat double precision, p_lng double precision
) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  update public.profissionais set
    posicao = extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
    posicao_em = now()
  where pessoa_id = eu and online;
  return found;
end $$;

revoke execute on function public.mandar_posicao(double precision, double precision) from public, anon;
grant execute on function public.mandar_posicao(double precision, double precision) to authenticated;

commit;
notify pgrst, 'reload schema';
