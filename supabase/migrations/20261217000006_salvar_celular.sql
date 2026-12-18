-- O celular confirmado no 1º "Chamar" ficava só no aparelho: ao recarregar
-- o app, a folha "Confirme seu celular" voltava. Agora fica na conta.
-- (O SMS do código ainda é simulado; quando for de verdade, esta função
-- passa a exigir o código conferido.)
create or replace function public.salvar_meu_celular(p_celular text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  d text := regexp_replace(coalesce(p_celular, ''), '\D', '', 'g');
begin
  if private.minha_pessoa() is null then
    raise exception 'sem_login';
  end if;
  -- Celular brasileiro: DDD + 9 + 8 dígitos.
  if d !~ '^[1-9][0-9]9[0-9]{8}$' then
    raise exception 'celular_invalido';
  end if;
  update public.pessoas set celular = d where id = private.minha_pessoa();
end $$;

revoke all on function public.salvar_meu_celular(text) from public, anon;
grant execute on function public.salvar_meu_celular(text) to authenticated;
