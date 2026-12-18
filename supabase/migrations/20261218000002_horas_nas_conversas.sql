-- #243: ao reabrir o app, a conversa traz as horas das etapas (a espera na
-- porta e o tempo de serviço continuam de onde estavam).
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
          'saiu_em', d.saiu_em, 'chegou_em', d.chegou_em,
          'iniciado_em', d.iniciado_em,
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
