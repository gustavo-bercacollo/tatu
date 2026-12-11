-- 10/12/2026: a Home mostra a foto (ou o avatar) dos profissionais
-- (RN-272, RN-273, RN-316, RN-317: "fotos de alguns", "com foto"). Até
-- aqui o servidor mandava só as iniciais. Vale também sem conta (RN-271).
--
-- Quem pode ver: a foto de perfil de um profissional aprovado e com conta
-- ativa é pública (aparece na Home para qualquer um). A do cliente
-- continua só para quem tem chamado ou conversa com ele
-- (20261210000001_foto_do_outro.sql). Nunca posição exata, sobrenome,
-- CPF ou contato.

-- ---------- Quem pode ver ----------

-- A pasta (1ª parte do caminho no bucket 'perfil') é de um profissional
-- aprovado? Em public, não em private: a regra do Storage roda com o
-- papel de quem chama, e quem está sem conta (anon) não usa o esquema
-- private.
create function public.foto_publica(pasta text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  pessoa uuid;
begin
  begin
    pessoa := pasta::uuid;
  exception when others then
    return false;
  end;
  return exists (select 1 from public.profissionais f
    join public.pessoas p on p.id = f.pessoa_id
    where f.pessoa_id = pessoa and f.verificacao = 'aprovada'
      and p.situacao = 'ativa');
end $$;
revoke execute on function public.foto_publica(text) from public;
grant execute on function public.foto_publica(text) to anon, authenticated;

create policy perfil_ver_profissional on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'perfil'
         and public.foto_publica(split_part(name, '/', 1)));

-- ---------- No local (RN-272, RN-273) ----------
-- Igual à de 20261206000005_perto_cards.sql, com 'foto' em 'fotos' e em
-- cada profissional de 'perto'.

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
             'foto', private.foto_de(a.pessoa_id),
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
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais,
                           'foto', private.foto_de(pessoa_id))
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

-- ---------- À distância (RN-316, RN-317) ----------
-- Igual à de 20261205000011_a_distancia.sql, com 'foto' em 'fotos' e em
-- 'destaques'.

create or replace function public.a_distancia_agora(p_profissao text default null)
returns jsonb
language sql stable security definer set search_path = '' as $$
  with atende as (
    select f.pessoa_id, x.profissao,
           private.online_agora(f) and not private.ocupado(f.pessoa_id) as agora
    from public.profissionais f
    join public.profissoes_do_profissional x on x.profissional_id = f.pessoa_id
    join public.pessoas p on p.id = f.pessoa_id and p.situacao = 'ativa'
    where f.verificacao = 'aprovada' and x.ativa
      and x.situacao <> 'pausada' and x.modo <> 'local'
  ),
  respostas as (
    select d.profissao,
           extract(epoch from d.aceito_em - d.criado_em) / 60.0 as min
    from public.pedidos d
    where d.modo = 'distancia' and d.aceito_em is not null
      and d.criado_em > now() - interval '30 days'
  ),
  pessoa as (
    select a.pessoa_id, bool_or(a.agora) as agora,
           split_part(p.nome, ' ', 1) as nome,
           -- Primeira letra do nome e do último sobrenome ("CM").
           upper(left(split_part(trim(p.nome), ' ', 1), 1)
                 || coalesce(left(substring(trim(p.nome) from '\s(\S+)$'), 1), '')
                 ) as iniciais,
           (select round(avg(v.nota)::numeric, 1) from public.avaliacoes v
             where v.avaliado_id = a.pessoa_id and v.conta_na_nota) as nota,
           (select count(*) from public.pedidos d
             where d.profissional_id = a.pessoa_id
               and d.situacao = 'concluido') as servicos
    from atende a
    join public.pessoas p on p.id = a.pessoa_id
    where p_profissao is null or a.profissao = p_profissao
    group by a.pessoa_id, p.nome
  )
  select jsonb_build_object(
    'total_online', (select count(distinct pessoa_id) from atende where agora),
    'total_atendem', (select count(distinct pessoa_id) from atende),
    -- Sem pedidos, nulo (greatest ignoraria o nulo e daria 1).
    'minutos', (select case when count(*) = 0 then null else
                  greatest(1, ceil(percentile_cont(0.5)
                    within group (order by min)))::int end from respostas),
    -- RN-316: iniciais de alguns online (os mais bem avaliados).
    'fotos', case when p_profissao is null then coalesce((
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais,
                           'foto', private.foto_de(pessoa_id))
                         order by nota desc nulls last, servicos desc)
        from (select * from pessoa where agora
              order by nota desc nulls last, servicos desc limit 5) t
      ), '[]'::jsonb) else '[]'::jsonb end,
    'profissoes', coalesce((select jsonb_object_agg(profissao, jsonb_build_object(
        'online', online, 'atendem', atendem)) from (
          select profissao,
                 count(distinct pessoa_id) filter (where agora) as online,
                 count(distinct pessoa_id) as atendem
          from atende group by profissao) t), '{}'::jsonb),
    -- RN-317: a profissão escolhida.
    'escolhida', case when p_profissao is null then null else jsonb_build_object(
      'minutos', (select case when count(*) = 0 then null else
                    greatest(1, ceil(percentile_cont(0.5)
                      within group (order by min)))::int end
                  from respostas where profissao = p_profissao),
      -- Até 3 online, primeiro os mais bem avaliados (RN-94).
      'destaques', coalesce((
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais,
                 'foto', private.foto_de(pessoa_id),
                 'nota', nota, 'servicos', servicos)
                 order by nota desc nulls last, servicos desc)
        from (select * from pessoa where agora
              order by nota desc nulls last, servicos desc limit 3) t
      ), '[]'::jsonb),
      -- Ninguém online: iniciais de alguns que atendem (RN-317).
      'nomes', coalesce((
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais)
                         order by nota desc nulls last, servicos desc)
        from (select * from pessoa
              order by nota desc nulls last, servicos desc limit 3) t
      ), '[]'::jsonb)
    ) end
  )
$$;
