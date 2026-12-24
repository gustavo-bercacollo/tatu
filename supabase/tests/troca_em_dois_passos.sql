-- Teste da migração 20261224000001. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  ua uuid := gen_random_uuid(); n integer; ok boolean;
begin
  insert into auth.users (id, email) values (ua, 'a@teste.invalid');
  perform set_config('request.jwt.claims', jsonb_build_object('sub', ua, 'role', 'authenticated')::text, true);

  -- Pediu a troca: o código do novo fica guardado e não sai.
  perform public.guardar_codigo_troca(ua, 'novo@teste.invalid', '222222');
  update auth.users set email_change = 'novo@teste.invalid', email_change_confirm_status = 0,
    email_change_sent_at = now() - interval '9 minutes' where id = ua;
  if public.codigo_da_troca(ua) is not null then
    raise exception 'FALHOU: o código do novo saiu antes do atual confirmar'; end if;
  ok := false;
  begin perform public.reenviar_codigo_da_troca();
  exception when others then ok := sqlerrm = 'troca_vencida'; end;
  if not ok then raise exception 'FALHOU: reenviou antes do atual confirmar'; end if;

  -- O atual confirmou: sai o do novo, valendo 10 minutos de novo.
  update auth.users set email_change_confirm_status = 1 where id = ua;
  if public.codigo_da_troca(ua) is distinct from
     '{"para":"novo@teste.invalid","codigo":"222222"}'::jsonb then
    raise exception 'FALHOU: não mandou o código do novo'; end if;
  if (select email_change_sent_at from auth.users where id = ua) < now() - interval '1 minute' then
    raise exception 'FALHOU: o código do novo já nasce quase vencido'; end if;
  select count(*) into n from private.limites_uso
    where acao = 'codigo_email' and chave = 'novo@teste.invalid';
  if n <> 1 then raise exception 'FALHOU: contou % envios', n; end if;

  -- Reenviar conta no limite de 3 a cada 15 min.
  perform public.reenviar_codigo_da_troca();
  perform public.reenviar_codigo_da_troca();
  ok := false;
  begin perform public.reenviar_codigo_da_troca();
  exception when sqlstate 'PT429' then ok := true; end;
  if not ok then raise exception 'FALHOU: reenviou sem limite'; end if;

  -- Pediu para outro e-mail: o código velho não serve.
  update auth.users set email_change = 'outro@teste.invalid' where id = ua;
  if public.codigo_da_troca(ua) is not null then
    raise exception 'FALHOU: mandaria o código de outro e-mail'; end if;

  -- Trocou: some o código e a pessoa acompanha.
  update auth.users set email = 'novo@teste.invalid', email_change = '',
    email_change_confirm_status = 0 where id = ua;
  if exists (select 1 from private.trocas_email where auth_id = ua) then
    raise exception 'FALHOU: o código ficou guardado'; end if;
  if (select p.email from public.pessoas p join public.acessos a on a.pessoa_id = p.id
      where a.auth_id = ua) is distinct from 'novo@teste.invalid' then
    raise exception 'FALHOU: a pessoa ficou com o e-mail antigo'; end if;

  -- O app não lê nem grava códigos.
  if has_function_privilege('authenticated', 'public.codigo_da_troca(uuid)', 'execute')
     or has_function_privilege('anon', 'public.codigo_da_troca(uuid)', 'execute')
     or has_function_privilege('authenticated', 'public.guardar_codigo_troca(uuid,text,text)', 'execute')
     or has_function_privilege('anon', 'public.reenviar_codigo_da_troca()', 'execute')
     or has_table_privilege('authenticated', 'private.trocas_email', 'select') then
    raise exception 'FALHOU: o app alcança o código'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
