-- RN-273 (v70, 06/12/2026): depois de descrever, o cliente vê os
-- profissionais mais perto da profissão escolhida: 1 card largo, 2 lado a
-- lado ou os 3 mais perto. Cada profissão passa a trazer 'perto' com até
-- 3 ativos no raio, do mais perto ao mais longe: primeiro nome, iniciais,
-- nota, serviços feitos, distância arredondada (0,1 km) e minutos até
-- chegar. Nunca posição exata, sobrenome, foto, CPF ou contato (RN-19).
-- O resto é igual à versão de 20261205000012_perto_fotos.sql.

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
  ),
  -- RN-273: por profissão, os 3 ativos mais perto.
  perto as (
    select profissao, jsonb_agg(jsonb_build_object(
             'nome', a.nome, 'iniciais', a.iniciais,
             'nota', round(a.nota::numeric, 1),
             'servicos', (select count(*) from public.pedidos d
                          where d.profissional_id = a.pessoa_id
                            and d.situacao = 'concluido'),
             'km', round(k.km::numeric, 1),
             'minutos', round(k.km * 60 / 25) + 5)
           order by k.km) as lista
    from (select c.profissao, c.pessoa_id, min(c.km) as km,
                 row_number() over (partition by c.profissao
                                    order by min(c.km)) as n
          from cobre c
          where c.agora and c.no_raio and c.modo <> 'distancia'
          group by c.profissao, c.pessoa_id) k
    join ativos a on a.pessoa_id = k.pessoa_id
    where k.n <= 3
    group by profissao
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
    'profissoes', coalesce((select jsonb_object_agg(x.profissao, jsonb_build_object(
        'ativos', x.ativos,
        'atendem', x.atendem,
        'distancia', x.distancia,
        'minutos', case when x.km is null then null else round(x.km * 60 / 25) + 5 end,
        'perto', coalesce(y.lista, '[]'::jsonb)
      )) from por_profissao x left join perto y on y.profissao = x.profissao),
      '{}'::jsonb)
  )
$$;
