-- Correção (05/12/2026, teste do Gustavo): abrir o app de novo com a mesma
-- conta (outra aba ou aparelho) deixa o profissional offline no servidor
-- (RN-10), mas o app que já estava online continua mostrando "online" e
-- os pedidos não chegam. O app só consulta os chamados enquanto está
-- online; então cada consulta também mantém o online no servidor (com
-- cadastro aprovado e posição de menos de 15 minutos, RN-11).
create or replace function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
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
      'cliente_pedidos', (select count(*) from public.pedidos o
                          where o.cliente_id = d.cliente_id and o.situacao = 'concluido'),
      'cliente_nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - interval '45 seconds'), '[]'::jsonb);
end $$;
