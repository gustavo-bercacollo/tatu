-- #368 (RN-345, RN-373): até 3 trocas de e-mail por conta a cada 30 dias.
-- O limite de códigos conta por endereço: trocando para um endereço novo a
-- cada vez, a contagem recomeçava e dava para trocar sem parar. O gancho
-- `enviar-email` pergunta aqui antes de mandar qualquer código da troca.
-- Entrar na conta não passa por este limite.
--
-- Aplicar ANTES de publicar a função `enviar-email`.
begin;

-- Só quando trocou; nunca de qual e-mail para qual.
create table private.trocas_email_feitas (
  auth_id uuid not null references auth.users (id) on delete cascade,
  em timestamptz not null default now()
);
create index on private.trocas_email_feitas (auth_id, em);
alter table private.trocas_email_feitas enable row level security;

-- O primeiro e-mail da conta (não havia nenhum) não é troca.
create function private.contar_troca_email() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.trocas_email_feitas (auth_id) values (new.id);
  return new;
end $$;
revoke execute on function private.contar_troca_email() from public;

create trigger contar_troca_email after update of email on auth.users
  for each row when (coalesce(old.email, '') <> ''
                     and new.email is distinct from old.email)
  execute function private.contar_troca_email();

-- Só o gancho chama. `libera_em`: quando a troca que falta sair da conta
-- completa os 30 dias.
create function public.pode_trocar_email(p_auth uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  maximo integer := greatest(private.config('limite_trocas_email', 3), 1);
  dias integer := private.config('limite_trocas_email_dias', 30);
  feitas timestamptz[];
begin
  select array_agg(em order by em desc) into feitas
    from private.trocas_email_feitas
   where auth_id = p_auth and em > now() - make_interval(days => dias);
  if coalesce(cardinality(feitas), 0) < maximo then
    return jsonb_build_object('ok', true);
  end if;
  return jsonb_build_object('ok', false,
    'libera_em', feitas[maximo] + make_interval(days => dias));
end $$;
revoke execute on function public.pode_trocar_email(uuid)
  from public, anon, authenticated;
grant execute on function public.pode_trocar_email(uuid) to service_role;

select cron.schedule('tatu-limpar-trocas-feitas', '58 4 * * *', $$
  delete from private.trocas_email_feitas
   where em < now() - make_interval(days =>
     private.config('limite_trocas_email_dias', 30))$$);

commit;
notify pgrst, 'reload schema';
