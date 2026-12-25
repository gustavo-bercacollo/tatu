-- #431: o Firebase (ou o navegador) recusou o registro de um aparelho. O app
-- guarda esse registro e o mandava de novo a cada abertura, então o aparelho
-- nunca mais recebia aviso. Agora o servidor lembra dos recusados e o app
-- pede um registro novo.
begin;

-- Só a impressão digital: não dá para mandar aviso nem achar o aparelho.
create table public.aparelhos_recusados (
  impressao text primary key,
  recusado_em timestamptz not null default now()
);
alter table public.aparelhos_recusados enable row level security;
revoke all on public.aparelhos_recusados from anon, authenticated;

create function private.impressao_aparelho(p_endpoint text) returns text
language sql immutable set search_path = '' as $$
  select encode(sha256(convert_to(p_endpoint, 'UTF8')), 'hex')
$$;
revoke execute on function private.impressao_aparelho(text)
  from public, anon, authenticated;

create or replace function public.aparelho_push_invalido(p_endpoint text) returns void
language sql security definer set search_path = '' as $$
  insert into public.aparelhos_recusados (impressao)
    values (private.impressao_aparelho(p_endpoint))
    on conflict (impressao) do update set recusado_em = now();
  delete from public.aparelhos_recusados
    where recusado_em < now() - interval '180 days';
  delete from public.aparelhos_push where endpoint = p_endpoint
$$;

-- Falso = registro recusado: nada foi guardado e o app precisa de um novo.
-- O app antigo ignora a resposta.
drop function public.registrar_aparelho_push(text, text, text, text);
create function public.registrar_aparelho_push(
  p_tipo text,
  p_endpoint text,
  p_p256dh text default null,
  p_auth text default null
) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_tipo not in ('fcm', 'web') or coalesce(p_endpoint, '') = '' then
    raise exception 'aparelho_invalido';
  end if;
  if exists (select 1 from public.aparelhos_recusados
             where impressao = private.impressao_aparelho(p_endpoint)) then
    return false;
  end if;
  insert into public.aparelhos_push (endpoint, tipo, pessoa_id, p256dh, auth)
    values (p_endpoint, p_tipo, eu, p_p256dh, p_auth)
  on conflict (endpoint) do update
    set tipo = excluded.tipo, pessoa_id = excluded.pessoa_id,
        p256dh = excluded.p256dh,
        auth = excluded.auth, criado_em = now();
  return true;
end $$;
revoke all on function public.registrar_aparelho_push(text, text, text, text) from public, anon;
grant execute on function public.registrar_aparelho_push(text, text, text, text) to authenticated;

commit;
notify pgrst, 'reload schema';
