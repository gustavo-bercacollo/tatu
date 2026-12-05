-- Fase 4: chat e valor pelo servidor (RN-26, RN-27, RN-28, RN-229).
-- Sem Realtime por enquanto: cada lado consulta a conversa do pedido a
-- cada poucos segundos (conversa_do_pedido). Pagamento de verdade (reserva
-- no cartão, RN-30) fica para a fase de pagamentos.

-- Quem participa do pedido (cliente ou quem foi escolhido) e com que papel.
create function private.papel_no_pedido(p uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case
    when d.cliente_id = private.minha_pessoa() then 'cliente'
    when d.profissional_id = private.minha_pessoa() then 'profissional'
  end
  from public.pedidos d where d.id = p
$$;

create function private.conversa_do_pedido(p uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select v.id from public.pedidos d
  join public.conversas v on v.cliente_id = d.cliente_id
    and v.profissional_id = d.profissional_id
  where d.id = p
$$;

-- RN-229: o valor vale 30 minutos no chamado imediato e 24 horas à
-- distância (exemplos).
create function private.validade(p uuid) returns timestamptz
language sql stable set search_path = '' as $$
  select now() + case when d.modo = 'distancia' then interval '24 hours'
                      else interval '30 minutes' end
  from public.pedidos d where d.id = p
$$;

-- Mensagem no chat do pedido. Link é recusado pela tabela (RN-124).
create function public.enviar_mensagem(p_pedido uuid, p_texto text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  conversa uuid := private.conversa_do_pedido(p_pedido);
begin
  if private.papel_no_pedido(p_pedido) is null or conversa is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if not private.posso_escrever(conversa, p_pedido) then
    raise exception 'chat_bloqueado';
  end if;
  insert into public.mensagens (conversa_id, autor_id, pedido_id, texto)
    values (conversa, private.minha_pessoa(), p_pedido, trim(p_texto));
end $$;

-- RN-26/RN-27: o profissional envia visita + serviço (até 3 rodadas). O
-- valor anterior ainda pendente é substituído (RN-229).
create function public.enviar_valor(
  p_pedido uuid,
  p_visita_centavos integer,
  p_servico_centavos integer
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  rodadas integer;
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'profissional'
     or not exists (select 1 from public.pedidos
                    where id = p_pedido and situacao = 'negociando') then
    raise exception 'pedido_nao_encontrado';
  end if;
  select count(*) into rodadas from public.propostas
    where pedido_id = p_pedido and tipo = 'valor';
  if rodadas >= 3 then
    raise exception 'sem_rodadas';
  end if;
  update public.propostas set situacao = 'substituida'
    where pedido_id = p_pedido and situacao = 'pendente';
  insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada,
                                visita_centavos, servico_centavos, vale_ate)
    values (p_pedido, private.conversa_do_pedido(p_pedido),
            private.minha_pessoa(), 'valor', rodadas + 1,
            greatest(p_visita_centavos, 0), greatest(p_servico_centavos, 0),
            private.validade(p_pedido));
end $$;

-- RN-27: o cliente pede outro valor (não no 3º valor: aí só confirma ou
-- recusa, RN-300).
create function public.pedir_outro_valor(p_pedido uuid, p_total_centavos integer)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v public.propostas;
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into v from public.propostas
    where pedido_id = p_pedido and situacao = 'pendente' and tipo = 'valor'
    for update;
  if v.id is null then
    raise exception 'valor_indisponivel';
  end if;
  if v.rodada >= 3 then
    raise exception 'sem_rodadas';
  end if;
  update public.propostas set situacao = 'recusada' where id = v.id;
  insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada,
                                visita_centavos, servico_centavos, vale_ate)
    values (p_pedido, v.conversa_id, private.minha_pessoa(), 'contraproposta',
            v.rodada, 0, greatest(p_total_centavos, 0),
            private.validade(p_pedido));
end $$;

-- Confirma o valor pendente do outro lado: o cliente confirma o valor do
-- profissional; o profissional aceita o valor pedido pelo cliente. O
-- endereço exato é liberado ao profissional (RN-28).
create function public.confirmar_valor(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  papel text := private.papel_no_pedido(p_pedido);
  v public.propostas;
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into v from public.propostas
    where pedido_id = p_pedido and situacao = 'pendente'
      and tipo = case when papel = 'cliente' then 'valor' else 'contraproposta' end
    for update;
  if v.id is null or v.vale_ate < now() then
    raise exception 'valor_indisponivel';
  end if;
  update public.propostas set situacao = 'confirmada' where id = v.id;
  update public.pedidos set situacao = 'valor_confirmado'
    where id = p_pedido and situacao = 'negociando';
end $$;

-- RN-27/RN-301: o cliente recusa o valor: sem acordo, nada é cobrado.
create function public.recusar_valor(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  update public.propostas set situacao = 'recusada'
    where pedido_id = p_pedido and situacao = 'pendente';
  update public.pedidos set situacao = 'sem_acordo'
    where id = p_pedido and situacao = 'negociando';
end $$;

-- O que mudou no chat do pedido: mensagens do outro lado desde [p_desde],
-- todos os valores (poucos por pedido) e, ao profissional, o endereço
-- exato só com o valor confirmado (RN-28).
create function public.conversa_do_pedido(p_pedido uuid, p_desde timestamptz)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  papel text := private.papel_no_pedido(p_pedido);
  d public.pedidos;
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
  return jsonb_build_object(
    'situacao', d.situacao,
    'mensagens', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'texto', m.texto, 'criada_em', m.criada_em)
        order by m.criada_em)
      from public.mensagens m
      where m.pedido_id = p_pedido and m.autor_id is distinct from eu
        and m.criada_em >= coalesce(p_desde, '-infinity')), '[]'::jsonb),
    'propostas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', v.id, 'minha', v.autor_id = eu, 'tipo', v.tipo,
        'rodada', v.rodada, 'situacao', v.situacao,
        'visita_centavos', v.visita_centavos,
        'servico_centavos', v.servico_centavos, 'vale_ate', v.vale_ate)
        order by v.criada_em)
      from public.propostas v where v.pedido_id = p_pedido), '[]'::jsonb),
    'endereco', case when papel = 'profissional' and d.modo = 'local'
        and d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico',
                           'aguardando_confirmacao','concluido')
      then (select jsonb_build_object('rua', e.rua, 'complemento', e.complemento,
                                      'cidade', e.cidade)
            from public.enderecos_do_pedido e where e.pedido_id = p_pedido)
      end
  );
end $$;

revoke execute on function
  private.papel_no_pedido(uuid), private.conversa_do_pedido(uuid),
  private.validade(uuid),
  public.enviar_mensagem(uuid, text),
  public.enviar_valor(uuid, integer, integer),
  public.pedir_outro_valor(uuid, integer), public.confirmar_valor(uuid),
  public.recusar_valor(uuid), public.conversa_do_pedido(uuid, timestamptz)
  from public, anon;
grant execute on function
  public.enviar_mensagem(uuid, text),
  public.enviar_valor(uuid, integer, integer),
  public.pedir_outro_valor(uuid, integer), public.confirmar_valor(uuid),
  public.recusar_valor(uuid), public.conversa_do_pedido(uuid, timestamptz)
  to authenticated;
