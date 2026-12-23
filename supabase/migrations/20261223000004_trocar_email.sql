-- #337 (RN-02, RN-373): trocar o e-mail de verdade.
-- Quem confere os códigos e muda o login é o Supabase Auth ("Secure email
-- change": código no e-mail atual e no novo). Aqui, a pessoa acompanha o
-- login: antes, só o app mudava o e-mail, e ele voltava ao reabrir.

create function private.email_do_acesso() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.pessoas set email = new.email
   where id = (select a.pessoa_id from public.acessos a where a.auth_id = new.id);
  return new;
end $$;

revoke execute on function private.email_do_acesso() from public;

create trigger email_do_acesso after update of email on auth.users
  for each row when (old.email is distinct from new.email)
  execute function private.email_do_acesso();

-- Ninguém escreve o próprio e-mail direto na tabela, sem código.
revoke update (email) on public.pessoas from authenticated;
