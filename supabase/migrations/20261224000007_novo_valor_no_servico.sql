-- #417 · RN-32, RN-223, RN-229, RN-240: novo valor no meio do serviço.
-- O profissional manda o total novo; o cliente confirma ou recusa. Só um
-- pendente por vez e, com 2 recusados, não manda outro. O combinado continua
-- valendo até o cliente confirmar.
begin;

-- Manda o novo valor. O valor da visita não muda (RN-33): o que cresce é o
-- serviço.
create function public.enviar_valor_no_servico(
  p_pedido uuid,
  p_servico_centavos integer,
  p_chave uuid default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  conversa uuid := private.conversa_do_pedido(p_pedido);
  d public.pedidos;
  atual public.propostas;
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'profissional'
     or conversa is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if not private.posso_escrever(conversa, p_pedido) then
    raise exception 'chat_bloqueado';
  end if;
  select * into d from public.pedidos where id = p_pedido for update;
  if p_chave is not null and exists (select 1 from public.propostas
      where autor_id = eu and chave = p_chave) then
    return; -- o mesmo toque mandado de novo
  end if;
  if d.situacao <> 'em_servico' or d.modo <> 'local' then
    raise exception 'valor_indisponivel';
  end if;
  update public.propostas set situacao = 'expirada'
    where pedido_id = p_pedido and situacao = 'pendente' and vale_ate < now();
  if exists (select 1 from public.propostas
             where pedido_id = p_pedido and situacao = 'pendente') then
    raise exception 'novo_valor_pendente';
  end if;
  if (select count(*) from public.propostas
      where pedido_id = p_pedido and tipo = 'novo_valor'
        and situacao = 'recusada')
     >= private.config('novos_valores_recusados', 2) then
    raise exception 'novos_valores_recusados';
  end if;
  select * into atual from public.propostas
    where pedido_id = p_pedido and situacao = 'confirmada'
    order by criada_em desc limit 1;
  if atual.id is null then
    raise exception 'valor_indisponivel';
  end if;
  if p_servico_centavos is null
     or p_servico_centavos <= atual.servico_centavos then
    raise exception 'novo_valor_menor';
  end if;
  insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada,
      visita_centavos, servico_centavos, vale_ate, chave)
    values (p_pedido, conversa, eu, 'novo_valor', 1, atual.visita_centavos,
      p_servico_centavos, private.validade(p_pedido), p_chave);
end $$;

-- O cliente responde àquele valor (pelo id: nunca a outro que chegou depois).
create function public.responder_valor_no_servico(p_valor uuid, p_aceito boolean)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v public.propostas;
  d public.pedidos;
  quer text := case when p_aceito then 'confirmada' else 'recusada' end;
begin
  if p_aceito is null then
    raise exception 'valor_indisponivel';
  end if;
  select * into v from public.propostas where id = p_valor and tipo = 'novo_valor';
  if v.id is null
     or private.papel_no_pedido(v.pedido_id) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- Mesma ordem das outras funções: o pedido primeiro.
  select * into d from public.pedidos where id = v.pedido_id for update;
  select * into v from public.propostas where id = p_valor for update;
  if v.situacao = quer then
    return; -- tocou duas vezes
  end if;
  if v.situacao <> 'pendente' or v.vale_ate < now()
     or d.situacao <> 'em_servico' then
    raise exception 'valor_indisponivel';
  end if;
  if p_aceito then
    -- Um só valor confirmado por pedido: é o que a conclusão cobra.
    update public.propostas set situacao = 'substituida'
      where pedido_id = v.pedido_id and situacao = 'confirmada';
  end if;
  update public.propostas set situacao = quer where id = v.id;
end $$;

revoke execute on function
  public.enviar_valor_no_servico(uuid, integer, uuid),
  public.responder_valor_no_servico(uuid, boolean)
  from public, anon;
grant execute on function
  public.enviar_valor_no_servico(uuid, integer, uuid),
  public.responder_valor_no_servico(uuid, boolean)
  to authenticated;

-- O serviço acabou (de qualquer jeito) sem resposta: vale o combinado.
create function private.expirar_valor_no_servico() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.propostas set situacao = 'expirada'
    where pedido_id = new.id and tipo = 'novo_valor' and situacao = 'pendente';
  return null;
end $$;
revoke execute on function private.expirar_valor_no_servico()
  from public, anon, authenticated;
create trigger expirar_valor_no_servico after update of situacao on public.pedidos
  for each row when (old.situacao = 'em_servico' and new.situacao <> 'em_servico')
  execute function private.expirar_valor_no_servico();

-- Quem espera a resposta vê na hora também no meio do serviço (o canal leva
-- só o tipo da novidade).
create trigger ao_vivo_resposta after update of situacao on public.propostas
  for each row when (new.tipo = 'novo_valor'
                     and old.situacao is distinct from new.situacao)
  execute function private.avisar_ao_vivo('proposta');

-- Os avisos do celular: "Pode ir até o endereço" não vale no meio do serviço.
create function private.aviso_valor_no_servico() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  total text := private.reais(new.visita_centavos + new.servico_centavos);
  dados jsonb := jsonb_build_object('tela', 'chat', 'pedido', new.pedido_id);
begin
  select * into d from public.pedidos where id = new.pedido_id;
  if tg_op = 'INSERT' then
    perform private.avisar(d.cliente_id, 'cliente', 'pagamento',
      private.primeiro_nome(d.profissional_id, 'O profissional')
        || ' enviou um novo valor',
      total || ' no total · Toque para responder.', dados);
  elsif new.situacao = 'confirmada' then
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(d.cliente_id, 'O cliente') || ' confirmou o novo valor',
      total || ' no total.', dados);
  elsif new.situacao = 'recusada' then
    perform private.avisar(d.profissional_id, 'profissional', 'valor',
      private.primeiro_nome(d.cliente_id, 'O cliente') || ' recusou o novo valor',
      'Continua valendo o combinado.', dados);
  end if;
  return null;
end $$;
revoke execute on function private.aviso_valor_no_servico()
  from public, anon, authenticated;

drop trigger aviso_proposta_nova on public.propostas;
create trigger aviso_proposta_nova after insert on public.propostas
  for each row when (new.tipo <> 'novo_valor')
  execute function private.aviso_proposta();
drop trigger aviso_proposta_confirmada on public.propostas;
create trigger aviso_proposta_confirmada after update of situacao on public.propostas
  for each row when (new.tipo <> 'novo_valor'
                     and old.situacao is distinct from new.situacao)
  execute function private.aviso_proposta();
create trigger aviso_valor_no_servico_novo after insert on public.propostas
  for each row when (new.tipo = 'novo_valor')
  execute function private.aviso_valor_no_servico();
create trigger aviso_valor_no_servico_resposta after update of situacao on public.propostas
  for each row when (new.tipo = 'novo_valor'
                     and old.situacao is distinct from new.situacao)
  execute function private.aviso_valor_no_servico();

commit;
notify pgrst, 'reload schema';
