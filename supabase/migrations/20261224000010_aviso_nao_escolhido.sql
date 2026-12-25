-- #116 · RN-305: quem esperava a escolha do cliente e não ficou com o pedido
-- sabe na hora, também com o app fechado.
begin;

create function private.aviso_nao_escolhido() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  cli text := private.com_artigo(new.cliente_id);
begin
  -- RN-302: ele mesmo desistiu.
  if new.situacao = 'buscando'
     and private.minha_pessoa() is not distinct from old.profissional_id then
    return null;
  end if;
  perform private.avisar(old.profissional_id, 'profissional', 'novo',
    cli || case new.situacao
      when 'buscando' then ' escolheu outro profissional'
      when 'pausado' then ' não escolheu a tempo'
      else ' cancelou o pedido' end,
    'Não conta contra você.'
      || case when (select f.online from public.profissionais f
                    where f.pessoa_id = old.profissional_id)
              then ' Você continua recebendo chamados.' else '' end,
    jsonb_build_object('tela', 'inicio', 'pedido', new.id), 3600);
  return null;
end $$;
revoke execute on function private.aviso_nao_escolhido()
  from public, anon, authenticated;

create trigger aviso_nao_escolhido after update of situacao on public.pedidos
  for each row when (old.situacao = 'aguardando_cliente'
                     and old.profissional_id is not null
                     and new.situacao in ('buscando', 'pausado', 'cancelado'))
  execute function private.aviso_nao_escolhido();

commit;
