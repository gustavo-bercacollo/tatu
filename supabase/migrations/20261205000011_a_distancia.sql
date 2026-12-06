-- Home à distância (RN-316, RN-317): quem está online à distância agora,
-- de todo o Brasil (RN-93: sem raio nem endereço). Números sempre reais.
--
-- Do profissional, só o que a regra pede: primeiro nome, iniciais (o app
-- ainda mostra iniciais de outras pessoas, não fotos), selo, nota e
-- serviços feitos. Nunca posição, sobrenome, foto, CPF ou contato.
--
-- PROVISÓRIO: "respondem em ~X min" é a mediana do tempo entre criar e o
-- primeiro aceite dos pedidos à distância dos últimos 30 dias (aceito_em
-- volta a nulo quando o cliente troca, então pedidos trocados ficam de
-- fora). Sem nenhum pedido no período, vem nulo e o app não mostra.

-- Online à distância: online agora (posição recente), livre e com a
-- profissão marcada "à distância" ou "os dois" (RN-97).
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
        select jsonb_agg(jsonb_build_object('nome', nome, 'iniciais', iniciais)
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

revoke execute on function public.a_distancia_agora(text) from public, anon;
-- RN-271: a Home sem conta também vê quem está online.
grant execute on function public.a_distancia_agora(text) to authenticated, anon;
