-- 10/12/2026: cliente e profissional veem a foto (ou o avatar) um do
-- outro (RN-05), nas telas que já mostravam "foto ou inicial":
-- "Encontramos…" (RN-302, RN-307), Novo chamado (RN-310), chat (RN-136)
-- e Mensagens. Antes, a regra do Storage só deixava cada um ler a própria
-- pasta e as funções não mandavam a foto: o app mostrava as iniciais.
--
-- Quem vê a foto de quem é a mesma condição do perfil_publico
-- (20261204000002_seguranca.sql): conversa em comum, o profissional com o
-- chamado da cliente (enviado ou aceito, RN-310: antes de aceitar) e a
-- cliente com quem aceitou o pedido dela. Um estranho não lê a foto.

-- ---------- Quem pode ver ----------

create function private.vejo_a_pessoa(pessoa uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select pessoa = private.minha_pessoa()
    or exists (select 1 from public.conversas c
      where (c.cliente_id = pessoa and c.profissional_id = private.minha_pessoa())
         or (c.profissional_id = pessoa and c.cliente_id = private.minha_pessoa()))
    or exists (select 1 from public.pedidos d
      join public.chamados h on h.pedido_id = d.id
      where (d.cliente_id = pessoa and h.profissional_id = private.minha_pessoa()
             and h.situacao in ('enviado','aceito'))
         or (h.profissional_id = pessoa and d.cliente_id = private.minha_pessoa()
             and h.situacao = 'aceito'))
$$;

-- As regras do Storage rodam com o papel de quem chama.
revoke execute on function private.vejo_a_pessoa(uuid) from public, anon;
grant execute on function private.vejo_a_pessoa(uuid) to authenticated;

drop policy perfil_ver on storage.objects;
create policy perfil_ver on storage.objects for select to authenticated
  using (bucket_id = 'perfil' and private.vejo_a_pessoa(private.pasta(name)));

-- Foto (caminho no bucket 'perfil') e avatar pronto da pessoa; nulo = sem
-- nenhum (o app mostra as iniciais). Só dentro das funções abaixo, que já
-- conferem quem pode ver.
create function private.foto_de(pessoa uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case when p.foto_url is null and p.avatar is null then null
    else jsonb_build_object('caminho', p.foto_url, 'avatar', p.avatar) end
  from public.pessoas p where p.id = pessoa
$$;
revoke execute on function private.foto_de(uuid) from public, anon, authenticated;

-- ---------- "Encontramos…" (RN-302) ----------
-- Igual à de 20261209000006_meu_pedido_buscando.sql, com a foto de quem
-- aceitou ('foto'). meu_pedido_buscando usa esta, então leva junto.

create or replace function public.acompanhar_pedido(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  select * into d from public.pedidos where id = p_pedido and cliente_id = eu;
  if d.id is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  perform private.expirar_escolha(p_pedido);
  perform private.distribuir(p_pedido);
  select * into d from public.pedidos where id = p_pedido;
  return jsonb_build_object(
    'situacao', d.situacao,
    'trocas', d.trocas,
    'aceito_em', d.aceito_em,
    'restante_escolha', private.restante_escolha(d),
    'enviados', (select count(*) from public.chamados where pedido_id = p_pedido),
    'liberado', case when d.situacao <> 'pausado' or d.liberado_id is null
      then null else (
      select jsonb_build_object('nome', s.nome, 'genero', s.genero)
      from public.pessoas s where s.id = d.liberado_id) end,
    'profissional', case when d.profissional_id is null then null else (
      select jsonb_build_object(
        'id', s.id,
        'nome', s.nome,
        'foto', private.foto_de(s.id),
        'genero', s.genero,
        'sobre', f.sobre,
        'especialidades', to_jsonb(coalesce(x.especialidades, '{}')),
        'distancia_km', c.distancia_km,
        'servicos', (select count(*) from public.pedidos o
                     where o.profissional_id = s.id and o.situacao = 'concluido'),
        'nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                 where a.avaliado_id = s.id and a.conta_na_nota)
      )
      from public.pessoas s
      join public.profissionais f on f.pessoa_id = s.id
      left join public.profissoes_do_profissional x
        on x.profissional_id = s.id and x.profissao = d.profissao
      left join public.chamados c
        on c.pedido_id = d.id and c.profissional_id = s.id
      where s.id = d.profissional_id) end
  );
end $$;

-- ---------- Novo chamado (RN-310) ----------
-- Igual à de 20261209000005_tempos_do_chamado.sql, com a foto da cliente
-- ('cliente_foto').

create or replace function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
  prazo integer := private.config('chamado_segundos', 90);
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  update public.profissionais f set online = true
    where f.pessoa_id = eu and not f.online and f.verificacao = 'aprovada'
      and f.posicao is not null
      and f.posicao_em > now() - interval '15 minutes'
      and exists (select 1 from public.pessoas s
                  where s.id = eu and s.situacao = 'ativa');
  for p in select id from public.pedidos where situacao = 'buscando'
             and criado_em > now() - interval '1 day' loop
    perform private.distribuir(p);
  end loop;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'pedido', d.id,
      'profissao', d.profissao,
      'descricao', d.descricao,
      'modo', d.modo,
      'bairro', d.bairro,
      'distancia_km', c.distancia_km,
      'cliente', split_part(coalesce(s.nome, ''), ' ', 1),
      'cliente_foto', private.foto_de(d.cliente_id),
      'cliente_pedidos', (select count(*) from public.pedidos o
                          where o.cliente_id = d.cliente_id and o.situacao = 'concluido'),
      'cliente_nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota),
      'segundos', prazo,
      'restante', greatest(prazo - extract(epoch from now() - c.enviado_em)::integer, 1)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - make_interval(secs => prazo)), '[]'::jsonb);
end $$;

-- ---------- Mensagens ----------
-- Igual à de 20261208000005_conversas_historico.sql, com a foto da outra
-- pessoa da conversa ('foto').

create or replace function public.minhas_conversas() returns jsonb
language sql stable security definer set search_path = '' as $$
  with eu as (select private.minha_pessoa() as id)
  select coalesce(jsonb_agg(x.j order by x.ultima_em desc), '[]'::jsonb)
  from (
    select coalesce(m.ultima_em, d.criado_em) as ultima_em,
      jsonb_build_object(
        'id', v.id,
        'sou_cliente', v.cliente_id = eu.id,
        'cliente', split_part(coalesce(c.nome, ''), ' ', 1),
        'cliente_genero', c.genero,
        'profissional', coalesce(s.nome, ''),
        'profissional_genero', s.genero,
        'foto', private.foto_de(case when v.cliente_id = eu.id
                                     then v.profissional_id else v.cliente_id end),
        'pedido', jsonb_build_object(
          'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
          'modo', d.modo, 'bairro', d.bairro, 'situacao', d.situacao,
          'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
          'visita_centavos', p.visita_centavos,
          'servico_centavos', p.servico_centavos),
        'mensagens', coalesce(m.lista, '[]'::jsonb),
        'nao_lidas', (select count(*) from public.mensagens n
          where n.conversa_id = v.id and n.autor_id is not null
            and n.autor_id <> eu.id
            and n.criada_em > coalesce((select l.lida_ate
              from public.leituras_conversa l
              where l.conversa_id = v.id and l.pessoa_id = eu.id),
              '-infinity'))
      ) as j
    from public.conversas v
    cross join eu
    join public.pessoas c on c.id = v.cliente_id
    join public.pessoas s on s.id = v.profissional_id
    -- O último pedido da conversa (com profissional escolhido).
    join lateral (select * from public.pedidos y
                  where y.cliente_id = v.cliente_id
                    and y.profissional_id = v.profissional_id
                  order by y.criado_em desc limit 1) d on true
    left join lateral (select x.visita_centavos, x.servico_centavos
                       from public.propostas x
                       where x.pedido_id = d.id and x.situacao = 'confirmada'
                       order by x.criada_em desc limit 1) p on true
    left join lateral (
      select max(t.criada_em) as ultima_em,
        jsonb_agg(jsonb_build_object(
            'id', t.id, 'texto', t.texto, 'minha', t.autor_id = eu.id,
            'pedido', t.pedido_id, 'criada_em', t.criada_em)
          order by t.criada_em) as lista
      from (select * from public.mensagens z
            where z.conversa_id = v.id and z.autor_id is not null
            order by z.criada_em desc limit 200) t
    ) m on true
    where eu.id in (v.cliente_id, v.profissional_id)
      and (m.lista is not null
           or d.cancelado_por is distinct from 'tatu')
  ) x
$$;
