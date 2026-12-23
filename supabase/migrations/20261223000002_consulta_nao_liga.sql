-- 23/12/2026 (issue #330, RN-10): consultar os chamados não liga ninguém.
-- Desde 20261205000007 cada consulta punha o profissional online (naquela
-- época, abrir o app em outro lugar o deixava offline; hoje não deixa). Ao
-- reabrir, o app consultava antes de saber que ele tinha ficado offline.
--
-- Igual à de 20261218000005, sem o `update`.
begin;

create or replace function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
  prazo integer := private.config('chamado_segundos', 90);
  so_dela integer := private.config('so_para_segundos', 120);
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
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
      'cliente_genero', s.genero,
      'cliente_pedidos', (select count(*) from public.pedidos o
                          where o.cliente_id = d.cliente_id and o.situacao = 'concluido'),
      'cliente_nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota),
      -- RN-178: o último serviço que este profissional fez para o cliente.
      'de_novo_em', case when x.dele then
        (select max(o.concluido_em) from public.pedidos o
          where o.cliente_id = d.cliente_id and o.profissional_id = eu
            and o.situacao = 'concluido') end,
      'segundos', x.tempo,
      'restante', greatest(x.tempo - extract(epoch from now() - c.enviado_em)::integer, 1)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    cross join lateral (select
      coalesce(d.so_para_id = eu and d.so_para_ate > now(), false) as dele,
      case when d.so_para_id = eu and d.so_para_ate > now()
           then so_dela else prazo end as tempo) x
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - make_interval(secs => x.tempo)), '[]'::jsonb);
end $$;

commit;
notify pgrst, 'reload schema';
