-- 11/12/2026: a foto (ou o avatar) do profissional nos pedidos concluídos
-- e no detalhe deles (RN-05). Antes a lista só mandava o nome e o app
-- mostrava as iniciais. Igual à de 20261206000002_ocupado_e_parados.sql,
-- com 'foto' (private.foto_de, de 20261210000001_foto_do_outro.sql; o
-- Storage já deixa a cliente ver a foto de quem aceitou o pedido dela).

create or replace function public.meus_pedidos_concluidos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
      'modo', d.modo, 'profissional', p.nome, 'genero', p.genero,
      'foto', private.foto_de(d.profissional_id),
      'rua', e.rua, 'bairro', d.bairro,
      'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
      'valor_confirmado_em', d.valor_confirmado_em,
      'saiu_em', d.saiu_em, 'iniciado_em', d.iniciado_em,
      'profissional_concluiu_em', d.profissional_concluiu_em,
      'cancelado', d.situacao = 'cancelado',
      'cancelado_em', d.cancelado_em,
      'deslocamento_centavos', d.deslocamento_centavos,
      'deslocamento_km', d.deslocamento_km,
      'visita_centavos', v.visita_centavos,
      'servico_centavos', v.servico_centavos,
      'avaliacao', (select jsonb_build_object(
          'nota', a.nota, 'elogios', to_jsonb(a.elogios),
          'comentario', a.comentario, 'criada_em', a.criada_em)
        from public.avaliacoes a
        where a.pedido_id = d.id and a.autor_id = d.cliente_id))
      order by coalesce(d.concluido_em, d.cancelado_em) desc), '[]'::jsonb)
  from public.pedidos d
  join public.pessoas p on p.id = d.profissional_id
  left join public.enderecos_do_pedido e on e.pedido_id = d.id
  left join lateral (select x.visita_centavos, x.servico_centavos
                     from public.propostas x
                     where x.pedido_id = d.id and x.situacao = 'confirmada'
                     order by x.criada_em desc limit 1) v on true
  where d.cliente_id = private.minha_pessoa()
    and (d.situacao = 'concluido'
         -- RN-325: conversa encerrada por falta de resposta não entra.
         or (d.situacao = 'cancelado' and d.cancelado_por in ('cliente','profissional')))
$$;
