-- RN-324/RN-35: o histórico do profissional (Atividade → Concluídos e
-- Ganhos). Espelho de meus_pedidos_concluidos, do lado de quem atendeu.
-- O endereço não vai: o serviço acabou.
create or replace function public.meus_servicos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', d.id, 'profissao', d.profissao, 'modo', d.modo,
      'situacao', d.situacao,
      'cliente', split_part(coalesce(c.nome, ''), ' ', 1),
      'genero', c.genero, 'foto', private.foto_de(d.cliente_id),
      'criado_em', d.criado_em,
      'valor_confirmado_em', d.valor_confirmado_em,
      'saiu_em', d.saiu_em, 'iniciado_em', d.iniciado_em,
      'profissional_concluiu_em', d.profissional_concluiu_em,
      'concluido_em', d.concluido_em,
      'cancelado_em', d.cancelado_em, 'cancelado_por', d.cancelado_por,
      'deslocamento_centavos', d.deslocamento_centavos,
      'deslocamento_km', d.deslocamento_km,
      'visita_centavos', v.visita_centavos,
      'servico_centavos', v.servico_centavos,
      'repassado_em', (select max(g.repassado_em) from public.pagamentos g
                       where g.pedido_id = d.id and g.situacao = 'repassado'),
      'avaliei', exists (select 1 from public.avaliacoes a
                         where a.pedido_id = d.id
                           and a.autor_id = d.profissional_id))
    order by coalesce(d.concluido_em, d.cancelado_em,
                      d.profissional_concluiu_em) desc), '[]'::jsonb)
  from public.pedidos d
  join public.pessoas c on c.id = d.cliente_id
  left join lateral (select x.visita_centavos, x.servico_centavos
                     from public.propostas x
                     where x.pedido_id = d.id and x.situacao = 'confirmada'
                     order by x.criada_em desc limit 1) v on true
  where d.profissional_id = private.minha_pessoa()
    and (d.situacao in ('aguardando_confirmacao', 'concluido')
         -- RN-325: conversa encerrada por falta de resposta não entra.
         or (d.situacao = 'cancelado'
             and d.cancelado_por in ('cliente', 'profissional')))
$$;
revoke all on function public.meus_servicos() from public, anon;
grant execute on function public.meus_servicos() to authenticated;
