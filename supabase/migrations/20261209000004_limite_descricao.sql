-- 09/12/2026: RN-342 — a descrição do pedido tem no máximo 500 caracteres
-- (exemplo, RN-247). O servidor recusa (não corta) o que passar, venha
-- do app ou de fora dele.
create function private.limite_descricao() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if char_length(coalesce(new.descricao, '')) > 500 then
    raise exception 'descricao_longa';
  end if;
  return new;
end $$;

create trigger limite_descricao before insert or update of descricao
  on public.pedidos
  for each row execute function private.limite_descricao();

revoke execute on function private.limite_descricao() from public;
