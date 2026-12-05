-- Login PROVISÓRIO por e-mail (código, sem senha: RN-02).
-- Esta é a única parte que liga o login do Supabase às pessoas. Para trocar por
-- celular (RN-274): ligar o login por telefone no painel. A função abaixo já
-- copia o telefone quando ele existir.

create function private.criar_pessoa_do_acesso() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  nova uuid;
begin
  insert into public.pessoas (email, celular)
    values (new.email, nullif(new.phone, ''))
    returning id into nova;
  insert into public.acessos (auth_id, pessoa_id) values (new.id, nova);
  return new;
end $$;

revoke execute on function private.criar_pessoa_do_acesso() from public;

create trigger criar_pessoa_do_acesso after insert on auth.users
  for each row execute function private.criar_pessoa_do_acesso();

-- Quem já tinha login antes desta migration também ganha a pessoa.
do $$
declare
  u record;
  nova uuid;
begin
  for u in select id, email, phone from auth.users
           where id not in (select auth_id from public.acessos) loop
    insert into public.pessoas (email, celular)
      values (u.email, nullif(u.phone, ''))
      returning id into nova;
    insert into public.acessos (auth_id, pessoa_id) values (u.id, nova);
  end loop;
end $$;
