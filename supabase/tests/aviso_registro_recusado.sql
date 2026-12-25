-- Testes da #431. Rodar DEPOIS da migração 20261224000011: termina com erro
-- de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  eu uuid;
  ficou boolean;
begin
  insert into auth.users (id, email) values (u, 'teste-431@exemplo.com');
  select pessoa_id into eu from public.acessos where auth_id = u;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', u, 'role', 'authenticated')::text, true);

  if public.registrar_aparelho_push('fcm', 'teste-431-a') is not true then
    r := r || 'registro bom recusado; ';
  end if;
  if public.registrar_aparelho_push('fcm', 'teste-431-a') is not true then
    r := r || 'registro bom repetido recusado; ';
  end if;

  perform public.aparelho_push_invalido('teste-431-a');
  if exists (select 1 from public.aparelhos_push where endpoint = 'teste-431-a') then
    r := r || 'recusado continuou na lista; ';
  end if;
  -- Em dois passos: na mesma instrução, a busca não veria o que mudou.
  ficou := public.registrar_aparelho_push('fcm', 'teste-431-a');
  if ficou is not false
     or exists (select 1 from public.aparelhos_push where endpoint = 'teste-431-a') then
    r := r || 'recusado voltou para a lista; ';
  end if;
  ficou := public.registrar_aparelho_push('fcm', 'teste-431-b');
  if ficou is not true
     or not exists (select 1 from public.aparelhos_push
                    where endpoint = 'teste-431-b' and pessoa_id = eu) then
    r := r || 'registro novo não entrou; ';
  end if;
  if exists (select 1 from public.aparelhos_recusados where impressao like '%teste-431%') then
    r := r || 'guardou o registro aberto; ';
  end if;
  if has_table_privilege('authenticated', 'public.aparelhos_recusados', 'select')
     or has_function_privilege('authenticated', 'public.aparelho_push_invalido(text)', 'execute')
     or has_function_privilege('anon', 'public.registrar_aparelho_push(text,text,text,text)', 'execute')
     or not has_function_privilege('authenticated', 'public.registrar_aparelho_push(text,text,text,text)', 'execute') then
    r := r || 'permissões erradas; ';
  end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
