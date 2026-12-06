-- RN-325 (06/12/2026): quando o profissional fica ocupado e as saídas
-- automáticas de cada bloqueio. Antes, qualquer pedido parado em
-- "negociando" prendia o profissional para sempre (ele sumia do "perto de
-- você" e não recebia chamados).
--
-- Bloqueia (private.ocupado):
--   * aguardando a escolha do cliente: só nos 3 minutos (RN-21, RN-302);
--   * negociando: uma negociação por vez, só enquanto tem movimento nos
--     últimos 30 minutos (até 3 ao mesmo tempo fica para depois: o app do
--     profissional ainda acompanha uma conversa só);
--   * valor confirmado, a caminho, chegou e em serviço (no local).
-- Saídas automáticas (private.liberar_parados, a cada minuto pelo pg_cron):
--   * negociação sem valor confirmado e sem mensagem nem valor novo por 30
--     min: encerrada sem custo e sem contar para ninguém (cancelado_por =
--     'tatu'); os dois apps mostram "Conversa encerrada por falta de
--     resposta";
--   * valor confirmado sem "Estou a caminho" em 15 min (RN-76: 10 min +
--     RN-77: 5 min do "Ainda vai?"): o pedido volta à busca, nada é
--     cobrado e conta um abandono; 3 em 30 dias pausam a conta (RN-79).
-- PROVISÓRIO: a caminho, chegou e em serviço dependem de o profissional
-- tocar no app (Cheguei, código, Concluir) ou de o cliente cancelar;
-- ainda sem saída automática (decisão pendente com o Gustavo).
-- PROVISÓRIO: pedido agendado ainda não existe; à distância não bloqueia
-- depois do valor (o andamento à distância ainda não está no servidor).

alter table public.pedidos drop constraint if exists pedidos_cancelado_por_check;
alter table public.pedidos add constraint pedidos_cancelado_por_check
  check (cancelado_por in ('cliente','profissional','tatu'));

-- RN-77/RN-79: abandonos do profissional (o app não lê).
create table public.abandonos (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  pedido_id uuid references public.pedidos (id) on delete set null,
  em timestamptz not null default now()
);
create index on public.abandonos (profissional_id, em);
alter table public.abandonos enable row level security;
revoke all on public.abandonos from anon, authenticated;

-- Último movimento da negociação: aceite, mensagem ou valor.
create function private.ultima_atividade(p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select greatest(
    (select coalesce(d.aceito_em, d.criado_em) from public.pedidos d where d.id = p),
    (select max(m.criada_em) from public.mensagens m where m.pedido_id = p),
    (select max(v.criada_em) from public.propostas v where v.pedido_id = p))
$$;

create or replace function private.ocupado(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos d
    where d.profissional_id = p and (
      (d.situacao = 'aguardando_cliente'
         and d.aceito_em > now() - interval '3 minutes')
      or (d.situacao = 'negociando'
         and private.ultima_atividade(d.id) > now() - interval '30 minutes')
      or (d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico')
         and d.modo = 'local')))
$$;

create function private.liberar_parados() returns void
language plpgsql security definer set search_path = '' as $$
declare
  d record;
begin
  -- RN-325: negociação parada há 30 min.
  for d in select x.id from public.pedidos x
           where x.situacao = 'negociando'
             and private.ultima_atividade(x.id) < now() - interval '30 minutes'
           for update skip locked loop
    update public.propostas set situacao = 'expirada'
      where pedido_id = d.id and situacao = 'pendente';
    update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
        cancelado_por = 'tatu', deslocamento_centavos = 0
      where id = d.id;
  end loop;

  -- RN-76/RN-77: valor confirmado e ele não saiu em 15 min.
  for d in select x.id, x.profissional_id from public.pedidos x
           where x.situacao = 'valor_confirmado' and x.modo = 'local'
             and coalesce(x.valor_confirmado_em, x.aceito_em, x.criado_em)
                 < now() - interval '15 minutes'
           for update skip locked loop
    insert into public.abandonos (profissional_id, pedido_id)
      values (d.profissional_id, d.id);
    update public.propostas set situacao = 'expirada'
      where pedido_id = d.id and situacao in ('pendente','confirmada');
    update public.chamados set situacao = 'liberado'
      where pedido_id = d.id and profissional_id = d.profissional_id;
    update public.pedidos set situacao = 'buscando', profissional_id = null,
        aceito_em = null, valor_confirmado_em = null, codigo_porta = null,
        codigo_erros = 0
      where id = d.id;
    -- RN-79: 3 abandonos em 30 dias pausam a conta.
    if (select count(*) from public.abandonos
        where profissional_id = d.profissional_id
          and em > now() - interval '30 days') >= 3 then
      update public.pessoas set situacao = 'pausada'
        where id = d.profissional_id and situacao = 'ativa';
      update public.profissionais set online = false
        where pessoa_id = d.profissional_id;
    end if;
    perform private.distribuir(d.id);
  end loop;
end $$;

revoke execute on function private.ultima_atividade(uuid),
  private.liberar_parados() from public, anon, authenticated;

-- O resto igual à de 20261206000001_cancelar_atendimento.sql.
create or replace function public.meus_pedidos_concluidos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
      'modo', d.modo, 'profissional', p.nome, 'genero', p.genero,
      'rua', e.rua, 'bairro', d.bairro,
      'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
      'valor_confirmado_em', d.valor_confirmado_em,
      'saiu_em', d.saiu_em, 'iniciado_em', d.iniciado_em,
      'profissional_concluiu_em', d.profissional_concluiu_em,
      'cancelado', d.situacao = 'cancelado',
      'cancelado_em', d.cancelado_em,
      'deslocamento_centavos', d.deslocamento_centavos,
      'deslocamento_km', d.deslocamento_km,
      'visita_centavos', v.visita_centavos,
      'servico_centavos', v.servico_centavos,
      'avaliacao', (select jsonb_build_object(
          'nota', a.nota, 'elogios', to_jsonb(a.elogios),
          'comentario', a.comentario, 'criada_em', a.criada_em)
        from public.avaliacoes a
        where a.pedido_id = d.id and a.autor_id = d.cliente_id))
      order by coalesce(d.concluido_em, d.cancelado_em) desc), '[]'::jsonb)
  from public.pedidos d
  join public.pessoas p on p.id = d.profissional_id
  left join public.enderecos_do_pedido e on e.pedido_id = d.id
  left join lateral (select x.visita_centavos, x.servico_centavos
                     from public.propostas x
                     where x.pedido_id = d.id and x.situacao = 'confirmada'
                     order by x.criada_em desc limit 1) v on true
  where d.cliente_id = private.minha_pessoa()
    and (d.situacao = 'concluido'
         -- RN-325: conversa encerrada por falta de resposta não entra.
         or (d.situacao = 'cancelado' and d.cancelado_por in ('cliente','profissional')))
$$;


-- A cada minuto (Supabase: extensão pg_cron).
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('tatu-liberar-parados', '* * * * *',
                     'select private.liberar_parados()');
