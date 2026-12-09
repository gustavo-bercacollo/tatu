-- 08/12/2026 (issue #82): escolhas de notificação na conta.
-- Antes ficavam só no celular e voltavam ao padrão ao abrir o app de novo
-- ou trocar de aparelho. A permissão do celular (Ajustes do sistema)
-- continua no aparelho: não vem para cá.

-- Uma linha por pessoa e modo ('cliente' ou 'profissional').
-- 'dados': {"avisos": {"aceitou": true, ...}, "som": "alerta", "vibrar": true}
create table public.preferencias_notificacao (
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  modo text not null check (modo in ('cliente', 'profissional')),
  dados jsonb not null,
  atualizado_em timestamptz not null default now(),
  primary key (pessoa_id, modo)
);

-- Só pelas funções abaixo.
alter table public.preferencias_notificacao enable row level security;

-- Guarda as escolhas da pessoa logada em um modo.
create function public.salvar_notificacoes(p_modo text, p_dados jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_modo not in ('cliente', 'profissional') then
    raise exception 'modo_invalido';
  end if;
  if jsonb_typeof(p_dados) <> 'object' or length(p_dados::text) > 2000 then
    raise exception 'notificacoes_invalidas';
  end if;
  insert into public.preferencias_notificacao (pessoa_id, modo, dados)
    values (eu, p_modo, p_dados)
  on conflict (pessoa_id, modo)
    do update set dados = excluded.dados, atualizado_em = now();
end $$;

-- As escolhas dos dois modos: {"cliente": {...}, "profissional": {...}}.
-- Modo nunca salvo não vem (o app usa o padrão).
create function public.minhas_notificacoes() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_object_agg(modo, dados), '{}'::jsonb)
  from public.preferencias_notificacao
  where pessoa_id = private.minha_pessoa()
$$;

revoke all on function public.salvar_notificacoes(text, jsonb) from public, anon;
revoke all on function public.minhas_notificacoes() from public, anon;
grant execute on function public.salvar_notificacoes(text, jsonb) to authenticated;
grant execute on function public.minhas_notificacoes() to authenticated;
