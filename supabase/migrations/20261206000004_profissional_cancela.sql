-- RN-44 e RN-319 (06/12/2026): o profissional cancela o atendimento pelo
-- menu ⋯ do chat (até o código da porta, RN-169). Antes, só a tela dele
-- fechava: o servidor não sabia e o cliente não via nada.
-- Nada é cobrado do cliente e a reserva é liberada (RN-44). O cliente fica
-- sabendo pela conversa do pedido ('cancelamento' com por =
-- 'profissional') e vê "teve um imprevisto" com "Chamar outro".
-- RN-64: cada cancelamento fica guardado para a posição na fila (o app
-- não lê).
--
-- PROVISÓRIO: a RN-44 pede que o app chame outro sozinho; por enquanto o
-- cliente toca em "Chamar outro [profissão]" (abre a busca nova na hora).

create table public.cancelamentos_profissional (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  pedido_id uuid not null references public.pedidos (id) on delete cascade,
  em timestamptz not null default now()
);
create index on public.cancelamentos_profissional (profissional_id, em);
alter table public.cancelamentos_profissional enable row level security;
revoke all on public.cancelamentos_profissional from anon, authenticated;

create function public.cancelar_atendimento_profissional(p_pedido uuid)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.profissional_id is distinct from eu then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- RN-169: depois do código (serviço começou) não dá para cancelar.
  if d.situacao not in ('negociando','valor_confirmado','a_caminho','chegou') then
    raise exception 'etapa_invalida';
  end if;
  update public.pedidos set situacao = 'cancelado',
      cancelado_em = now(), cancelado_por = 'profissional',
      deslocamento_centavos = 0, deslocamento_km = null
    where id = p_pedido;
  update public.propostas set situacao = 'expirada'
    where pedido_id = p_pedido and situacao = 'pendente';
  insert into public.cancelamentos_profissional (profissional_id, pedido_id)
    values (eu, p_pedido);
end $$;

revoke execute on function public.cancelar_atendimento_profissional(uuid)
  from public, anon;
grant execute on function public.cancelar_atendimento_profissional(uuid)
  to authenticated;
