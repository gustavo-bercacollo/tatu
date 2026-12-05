-- Andamento do serviço no local pelo servidor (depois do valor
-- confirmado): "Estou a caminho", "Cheguei", código na porta conferido
-- no servidor (RN-39, RN-167), "Concluir serviço" e a confirmação do
-- cliente (RN-31). Cobrança de verdade e prazos automáticos (RN-76 a
-- RN-82, as 2 horas da RN-31) ficam para depois. À distância (RN-95)
-- ainda não passa por aqui.

alter table public.pedidos
  add column codigo_porta text check (codigo_porta ~ '^[0-9]{4}$'),
  add column codigo_erros smallint not null default 0,
  add column saiu_em timestamptz,
  add column chegou_em timestamptz,
  add column iniciado_em timestamptz,
  add column profissional_concluiu_em timestamptz;

-- O código não pode ser lido direto da tabela (só o cliente o recebe,
-- por conversa_do_pedido). A posição exata do pedido também não: quem
-- recebeu o chamado só vê o bairro antes do valor (RN-28). O app lê tudo
-- pelas funções.
revoke select on public.pedidos from authenticated;
grant select (id, cliente_id, profissional_id, descricao, profissao, modo,
              bairro, situacao, criado_em, concluido_em, aceito_em, trocas,
              codigo_erros, saiu_em, chegou_em, iniciado_em,
              profissional_concluiu_em)
  on public.pedidos to authenticated;

-- RN-39: cada atendimento no local ganha um código novo ao confirmar.
create or replace function public.confirmar_valor(p_pedido uuid) returns void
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
  update public.pedidos set situacao = 'valor_confirmado',
      codigo_porta = case when modo = 'local'
        then lpad(floor(random() * 10000)::int::text, 4, '0') end
    where id = p_pedido and situacao = 'negociando';
end $$;

-- Só o profissional do pedido, na situação certa, passa à próxima.
create function private.avancar(p uuid, de text, para text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.papel_no_pedido(p) is distinct from 'profissional' then
    raise exception 'pedido_nao_encontrado';
  end if;
  update public.pedidos set situacao = para,
      saiu_em = case when para = 'a_caminho' then now() else saiu_em end,
      chegou_em = case when para = 'chegou' then now() else chegou_em end,
      profissional_concluiu_em = case when para = 'aguardando_confirmacao'
        then now() else profissional_concluiu_em end
    where id = p and situacao = de and modo = 'local';
  if not found then
    raise exception 'etapa_invalida';
  end if;
end $$;

-- RN-76: "Estou a caminho".
create function public.estou_a_caminho(p_pedido uuid) returns void
language sql security definer set search_path = '' as $$
  select private.avancar(p_pedido, 'valor_confirmado', 'a_caminho')
$$;

-- RN-80: "Cheguei".
create function public.cheguei(p_pedido uuid) returns void
language sql security definer set search_path = '' as $$
  select private.avancar(p_pedido, 'a_caminho', 'chegou')
$$;

-- RN-39/RN-167: o profissional digita o código que o cliente passa na
-- porta. Certo: o serviço começa. Três erros: bloqueia.
create function public.conferir_codigo(p_pedido uuid, p_codigo text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'profissional' then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido for update;
  if d.situacao <> 'chegou' then
    raise exception 'etapa_invalida';
  end if;
  if d.codigo_erros >= 3 then
    return 'bloqueado';
  end if;
  if d.codigo_porta = p_codigo then
    update public.pedidos set situacao = 'em_servico', iniciado_em = now()
      where id = p_pedido;
    return 'certo';
  end if;
  update public.pedidos set codigo_erros = codigo_erros + 1
    where id = p_pedido returning codigo_erros into d.codigo_erros;
  return case when d.codigo_erros >= 3 then 'bloqueado' else 'errado' end;
end $$;

-- RN-31/RN-171: "Concluir serviço": nada é cobrado ainda; o cliente
-- confirma.
create function public.concluir_servico(p_pedido uuid) returns void
language sql security definer set search_path = '' as $$
  select private.avancar(p_pedido, 'em_servico', 'aguardando_confirmacao')
$$;

-- RN-31: o cliente confirma a conclusão ("Sim, confirmar").
create function public.confirmar_conclusao(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  update public.pedidos set situacao = 'concluido', concluido_em = now()
    where id = p_pedido and situacao = 'aguardando_confirmacao';
  if not found then
    raise exception 'etapa_invalida';
  end if;
end $$;

-- O chat do pedido passa também o código ao cliente (só no local, até o
-- serviço começar).
create or replace function public.conversa_do_pedido(p_pedido uuid, p_desde timestamptz)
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
      end,
    'codigo', case when papel = 'cliente'
        and d.situacao in ('valor_confirmado','a_caminho','chegou')
      then d.codigo_porta end
  );
end $$;

revoke execute on function
  private.avancar(uuid, text, text),
  public.estou_a_caminho(uuid), public.cheguei(uuid),
  public.conferir_codigo(uuid, text), public.concluir_servico(uuid),
  public.confirmar_conclusao(uuid)
  from public, anon;
grant execute on function
  public.estou_a_caminho(uuid), public.cheguei(uuid),
  public.conferir_codigo(uuid, text), public.concluir_servico(uuid),
  public.confirmar_conclusao(uuid)
  to authenticated;
