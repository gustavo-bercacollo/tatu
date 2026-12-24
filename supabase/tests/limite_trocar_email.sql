-- Teste da migração 20261224000003. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  ua uuid := gen_random_uuid(); ub uuid := gen_random_uuid(); r jsonb; n integer;
begin
  insert into auth.users (id, email) values (ua, 'a0@teste.invalid'), (ub, null);

  -- Três trocas passam; a 4ª não, e diz quando libera.
  for i in 1..3 loop
    if not (public.pode_trocar_email(ua)->>'ok')::boolean then
      raise exception 'FALHOU: recusou a troca %', i; end if;
    update auth.users set email = 'a' || i || '@teste.invalid' where id = ua;
  end loop;
  r := public.pode_trocar_email(ua);
  if (r->>'ok')::boolean then raise exception 'FALHOU: deixou trocar a 4ª vez'; end if;
  if (r->>'libera_em')::timestamptz is distinct from now() + interval '30 days' then
    raise exception 'FALHOU: libera em %', r->>'libera_em'; end if;

  -- Mexer na conta sem mudar o e-mail não conta.
  update auth.users set email = email where id = ua;
  select count(*) into n from private.trocas_email_feitas where auth_id = ua;
  if n <> 3 then raise exception 'FALHOU: contou % trocas', n; end if;

  -- A mais antiga saiu dos 30 dias: libera uma.
  delete from private.trocas_email_feitas where auth_id = ua;
  insert into private.trocas_email_feitas values (ua, now() - interval '31 days'),
    (ua, now() - interval '20 days'), (ua, now() - interval '10 days');
  if not (public.pode_trocar_email(ua)->>'ok')::boolean then
    raise exception 'FALHOU: contou troca com mais de 30 dias'; end if;
  insert into private.trocas_email_feitas values (ua, now() - interval '1 day');
  r := public.pode_trocar_email(ua);
  if (r->>'libera_em')::timestamptz is distinct from now() + interval '10 days' then
    raise exception 'FALHOU: com 3 na janela, libera em %', r->>'libera_em'; end if;

  -- Entrar continua: o código de acesso não olha este limite.
  if not (public.contar_codigo_email('a3@teste.invalid')->>'ok')::boolean then
    raise exception 'FALHOU: travou o código para entrar'; end if;

  -- O primeiro e-mail da conta não é troca; e uma conta não gasta a da outra.
  update auth.users set email = 'b1@teste.invalid' where id = ub;
  if exists (select 1 from private.trocas_email_feitas where auth_id = ub)
     or not (public.pode_trocar_email(ub)->>'ok')::boolean then
    raise exception 'FALHOU: contou o primeiro e-mail'; end if;

  -- Conta excluída: some o registro.
  delete from auth.users where id = ua;
  if exists (select 1 from private.trocas_email_feitas where auth_id = ua) then
    raise exception 'FALHOU: ficou registro da conta excluída'; end if;

  if has_function_privilege('authenticated', 'public.pode_trocar_email(uuid)', 'execute')
     or has_function_privilege('anon', 'public.pode_trocar_email(uuid)', 'execute')
     or has_table_privilege('authenticated', 'private.trocas_email_feitas', 'select') then
    raise exception 'FALHOU: o app alcança o limite'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
