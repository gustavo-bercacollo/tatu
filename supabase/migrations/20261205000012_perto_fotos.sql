-- RN-272: o card "Agora perto de você" mostra as fotos de alguns dos
-- profissionais ativos. Como no à distância (RN-316), por enquanto vão o
-- primeiro nome e as iniciais (o app ainda mostra iniciais de outras
-- pessoas, não fotos). Nunca posição, sobrenome, foto, CPF ou contato.
-- O resto é igual à versão de 20261205000004_pedido.sql.
create or replace function public.perto_de_mim(p_lat double precision, p_lng double precision)
returns jsonb
language sql stable security definer set search_path = '' as $$
  with ponto as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  ),
  cobre as (
    select f.pessoa_id, x.profissao, x.modo,
           private.online_agora(f) and not private.ocupado(f.pessoa_id) as agora,
           case when f.posicao is null then null
                else extensions.st_distance(f.posicao, ponto.g) / 1000.0 end as km,
           f.posicao is not null
             and extensions.st_dwithin(f.posicao, ponto.g, 3000.0) as no_raio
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
  ),
  -- RN-272: alguns dos ativos no raio, os mais bem avaliados primeiro.
  ativos as (
    select c.pessoa_id,
           split_part(trim(p.nome), ' ', 1) as nome,
           -- Primeira letra do nome e do último sobrenome ("CM").
           upper(left(split_part(trim(p.nome), ' ', 1), 1)
                 || coalesce(left(substring(trim(p.nome) from '\s(\S+)$'), 1), '')
                 ) as iniciais,
           (select avg(v.nota) from public.avaliacoes v
             where v.avaliado_id = c.pessoa_id and v.conta_na_nota) as nota
    from cobre c
    join public.pessoas p on p.id = c.pessoa_id
    where c.agora and c.no_raio and c.modo <> 'distancia'
    group by c.pessoa_id, p.nome
  )
  select jsonb_build_object(
    'total_ativos', (select count(distinct pessoa_id) from cobre
                     where agora and no_raio and modo <> 'distancia'),
    'total_atendem', (select count(distinct pessoa_id) from cobre
                      where no_raio and modo <> 'distancia'),
    'fotos', coalesce((
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais)
                         order by nota desc nulls last)
        from (select * from ativos order by nota desc nulls last limit 5) t
      ), '[]'::jsonb),
    'profissoes', coalesce((select jsonb_object_agg(profissao, jsonb_build_object(
        'ativos', ativos,
        'atendem', atendem,
        'distancia', distancia,
        'minutos', case when km is null then null else round(km * 60 / 25) + 5 end
      )) from por_profissao), '{}'::jsonb)
  )
$$;
