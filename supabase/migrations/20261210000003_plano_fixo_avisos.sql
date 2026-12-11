-- 10/12/2026: avisos da negociação do plano fixo (RN-144, RN-210).
--
-- Antes, o pedido do plano e cada valor só apareciam para o outro lado
-- se ele abrisse a conversa certa: o profissional não ficava sabendo que
-- o cliente queria um plano. Agora cada passo vira aviso no celular
-- (mesma fila dos outros avisos, issue #87), e o toque abre a conversa
-- com a pessoa.

-- O pedido pelo qual a conversa dos dois anda (o mais recente entre
-- eles): é por ele que o toque no aviso acha a conversa.
create function private.pedido_da_conversa(p_cliente uuid, p_profissional uuid)
returns uuid
language sql stable security definer set search_path = '' as $$
  select id from public.pedidos
  where cliente_id = p_cliente and profissional_id = p_profissional
  order by criado_em desc limit 1
$$;

-- O cliente pediu o plano: o profissional responde com o valor.
create function private.aviso_plano_pedido() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.avisar(new.profissional_id, 'profissional', 'valor',
    private.primeiro_nome(new.cliente_id, 'Um cliente')
      || ' quer um plano fixo com você',
    'Mande o valor por visita. Toque para responder.',
    jsonb_build_object('tela', 'chat', 'pedido',
      private.pedido_da_conversa(new.cliente_id, new.profissional_id)));
  return null;
end $$;

create trigger aviso_plano_pedido after insert on public.planos_fixos
  for each row execute function private.aviso_plano_pedido();

-- Cada valor da negociação chega ao outro lado.
create function private.aviso_plano_proposta() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  p public.planos_fixos;
  dados jsonb;
  valor text := private.reais(new.centavos) || ' por visita';
begin
  select * into p from public.planos_fixos where id = new.plano_id;
  dados := jsonb_build_object('tela', 'chat', 'pedido',
    private.pedido_da_conversa(p.cliente_id, p.profissional_id));
  if new.do_cliente then
    perform private.avisar(p.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(p.cliente_id, 'O cliente')
        || ' pediu outro valor no plano',
      valor || ' · Toque para responder.', dados);
  elsif new.aceite then
    perform private.avisar(p.cliente_id, 'cliente', 'pagamento',
      private.primeiro_nome(p.profissional_id, 'O profissional')
        || ' aceitou o seu valor do plano',
      valor || ' · Toque para confirmar o plano.', dados);
  else
    perform private.avisar(p.cliente_id, 'cliente', 'pagamento',
      private.primeiro_nome(p.profissional_id, 'O profissional')
        || ' enviou o valor do plano',
      valor || ' · Toque para ver.', dados);
  end if;
  return null;
end $$;

create trigger aviso_plano_proposta after insert on public.propostas_plano
  for each row execute function private.aviso_plano_proposta();

-- O cliente confirmou (plano ativo) ou recusou o último valor (sem
-- acordo): o profissional fica sabendo.
create function private.aviso_plano_situacao() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  cli text := private.primeiro_nome(new.cliente_id, 'O cliente');
  dados jsonb := jsonb_build_object('tela', 'chat', 'pedido',
    private.pedido_da_conversa(new.cliente_id, new.profissional_id));
begin
  if old.status = 'pendente' and new.status = 'ativo' then
    perform private.avisar(new.profissional_id, 'profissional', 'valor',
      cli || ' confirmou o plano fixo',
      'Toque para ver as visitas.', dados);
  elsif old.status = 'pendente' and new.status = 'cancelado'
        and new.negociacao_recusada then
    perform private.avisar(new.profissional_id, 'profissional', 'valor',
      cli || ' recusou o valor do plano',
      'Sem acordo: o plano não começou.', dados);
  end if;
  return null;
end $$;

create trigger aviso_plano_situacao after update of status on public.planos_fixos
  for each row when (old.status is distinct from new.status)
  execute function private.aviso_plano_situacao();

revoke execute on function
  private.pedido_da_conversa(uuid, uuid),
  private.aviso_plano_pedido(),
  private.aviso_plano_proposta(),
  private.aviso_plano_situacao()
  from public, anon, authenticated;
