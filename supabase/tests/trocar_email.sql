-- Teste da migração 20261223000004. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  ua uuid := gen_random_uuid(); ub uuid := gen_random_uuid(); a uuid; b uuid;
begin
  -- O cadastro cria a pessoa com o e-mail do login.
  insert into auth.users (id, email) values (ua, 'a@teste.invalid'), (ub, 'b@teste.invalid');
  select pessoa_id into a from public.acessos where auth_id = ua;
  select pessoa_id into b from public.acessos where auth_id = ub;

  -- O Supabase trocou o login: a pessoa acompanha, e só ela.
  update auth.users set email = 'novo@teste.invalid' where id = ua;
  if (select email from public.pessoas where id = a) is distinct from 'novo@teste.invalid' then
    raise exception 'FALHOU: a pessoa ficou com o e-mail antigo'; end if;
  if (select email from public.pessoas where id = b) is distinct from 'b@teste.invalid' then
    raise exception 'FALHOU: mudou o e-mail de outra pessoa'; end if;

  -- Sem código, ninguém muda o e-mail pela tabela; a foto continua podendo.
  if has_column_privilege('authenticated', 'public.pessoas', 'email', 'update') then
    raise exception 'FALHOU: dá para trocar o e-mail sem código'; end if;
  if not has_column_privilege('authenticated', 'public.pessoas', 'foto_url', 'update') then
    raise exception 'FALHOU: tirou a permissão da foto'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
