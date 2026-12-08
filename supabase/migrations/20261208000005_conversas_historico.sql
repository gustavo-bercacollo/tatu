-- 08/12/2026 (issue #95): as conversas e o histórico do chat voltam ao
-- reabrir o app ou entrar em outro celular, nos dois modos (RN-42: a
-- conversa não fecha depois do serviço; RN-155: não lidas).
-- `minhas_conversas` lista cada conversa da pessoa (um cliente com um
-- profissional) com o último pedido, as mensagens e quantas ainda não foram
-- lidas; `ler_conversa` marca como lida. As mensagens continuam saindo por
-- `enviar_mensagem` (com o último pedido da conversa).

create table public.leituras_conversa (
  conversa_id uuid not null references public.conversas (id) on delete cascade,
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  lida_ate timestamptz not null default now(),
  primary key (conversa_id, pessoa_id)
);
alter table public.leituras_conversa enable row level security;

-- RN-155: abriu a conversa, leu tudo até agora.
create function public.ler_conversa(p_conversa uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if not exists (select 1 from public.conversas v where v.id = p_conversa
                 and eu in (v.cliente_id, v.profissional_id)) then
    raise exception 'conversa_nao_encontrada';
  end if;
  insert into public.leituras_conversa (conversa_id, pessoa_id, lida_ate)
    values (p_conversa, eu, now())
  on conflict (conversa_id, pessoa_id) do update set lida_ate = now();
end $$;

-- As conversas da pessoa, a mais recente primeiro. O profissional vê só o
-- primeiro nome do cliente (como no pedido). Até 200 mensagens por
-- conversa (as últimas). RN-325: conversa só com pedido encerrado pelo
-- Tatu por falta de resposta, e sem mensagem, não entra.
create function public.minhas_conversas() returns jsonb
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

revoke execute on function public.ler_conversa(uuid),
  public.minhas_conversas() from public, anon;
grant execute on function public.ler_conversa(uuid),
  public.minhas_conversas() to authenticated;
