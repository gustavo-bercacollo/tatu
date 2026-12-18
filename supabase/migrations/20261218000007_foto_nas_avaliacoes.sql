-- 18/12/2026 (#282): a foto (ou o avatar) da outra pessoa nas avaliações
-- recebidas e enviadas (RN-05). Igual à de 20261205000009_avaliacoes.sql,
-- com 'foto' (private.foto_de). O Storage já deixa ver a foto de quem tem
-- conversa em comum, e toda avaliação vem de um atendimento com conversa.

create or replace function public.minhas_avaliacoes() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'recebidas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'pedido', a.pedido_id,
        'nome', private.nome_curto(p.nome), 'genero', p.genero,
        'foto', private.foto_de(a.autor_id),
        'papel', case when d.profissional_id = a.avaliado_id
                      then 'profissional' else 'cliente' end,
        'profissao', d.profissao, 'descricao', d.descricao,
        'nota', a.nota, 'elogios', to_jsonb(a.elogios),
        'comentario', a.comentario, 'criada_em', a.criada_em,
        'contestada', a.contestada_em is not null)
        order by a.criada_em desc)
      from public.avaliacoes a
      join public.pessoas p on p.id = a.autor_id
      join public.pedidos d on d.id = a.pedido_id
      where a.avaliado_id = private.minha_pessoa() and a.conta_na_nota),
      '[]'::jsonb),
    'enviadas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'pedido', a.pedido_id,
        'nome', private.nome_curto(p.nome), 'genero', p.genero,
        'foto', private.foto_de(a.avaliado_id),
        'papel', case when d.cliente_id = a.autor_id
                      then 'cliente' else 'profissional' end,
        'profissao', d.profissao, 'descricao', d.descricao,
        'nota', a.nota, 'elogios', to_jsonb(a.elogios),
        'comentario', a.comentario, 'criada_em', a.criada_em,
        'editavel_ate', case when d.cliente_id = a.autor_id
                             then a.criada_em + interval '7 days' end)
        order by a.criada_em desc)
      from public.avaliacoes a
      join public.pessoas p on p.id = a.avaliado_id
      join public.pedidos d on d.id = a.pedido_id
      where a.autor_id = private.minha_pessoa()), '[]'::jsonb)
  )
$$;
