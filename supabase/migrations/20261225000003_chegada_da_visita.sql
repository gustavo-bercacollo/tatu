-- 25/12/2026 (#147, RN-165): a previsão da visita do plano saía "0 segundo"
-- e o cliente recebia "está chegando" logo na saída. O app não manda os
-- segundos, e no Postgres greatest(null, 0) é 0, não nulo: a conta pela
-- distância nunca era usada.
do $$
declare
  f regprocedure := 'public.enviar_posicao_visita(uuid, double precision, double precision, integer)';
  def text := pg_get_functiondef(f);
  antigo text := 'coalesce(greatest(p_segundos, 0),';
begin
  if position(antigo in def) = 0 then raise exception 'trecho não encontrado'; end if;
  execute replace(def, antigo,
    'coalesce(case when p_segundos is not null then greatest(p_segundos, 0) end,');
end $$;
