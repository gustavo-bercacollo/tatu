-- #238: ponto do endereço no mapa, para o cliente e o profissional se
-- verem no lugar certo. RN-28: o profissional só recebe depois do valor
-- confirmado, e só enquanto o atendimento está de pé.
create or replace function public.lugar_do_pedido(p_pedido uuid)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('lat', d.latitude, 'lng', d.longitude)
  from public.pedidos d
  where d.id = p_pedido
    and d.modo = 'local'
    and d.latitude is not null and d.longitude is not null
    and (d.cliente_id = private.minha_pessoa()
         or (d.profissional_id = private.minha_pessoa()
             and d.situacao in ('valor_confirmado', 'a_caminho', 'chegou',
                                'em_servico', 'aguardando_confirmacao')))
$$;

revoke all on function public.lugar_do_pedido(uuid) from public, anon;
grant execute on function public.lugar_do_pedido(uuid) to authenticated;
