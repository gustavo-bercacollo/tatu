-- Teste da migração 20261224000005. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  antes bigint; n bigint; r record;
begin
  -- Nenhuma outra função chama a rede nem tem o endereço escrito.
  for r in select p.oid::regprocedure::text f from pg_proc p
           join pg_namespace s on s.oid = p.pronamespace
           where s.nspname in ('public', 'private')
             and p.prosrc ~ 'http_post|http_get|supabase\.co' loop
    if r.f <> 'private.chamar_servidor(text,jsonb,integer)' then
      raise exception 'FALHOU: % ainda chama direto', r.f; end if;
  end loop;

  -- Sem endereço (sandbox): nada é chamado.
  update private.servidor set endereco = '';
  select count(*) into antes from net.http_request_queue;
  perform private.mandar_avisos();
  perform private.mandar_codigo_da_troca(gen_random_uuid());
  perform private.chamar_servidor('avisar-time', '{"a":1}');
  select count(*) - antes into n from net.http_request_queue;
  if n <> 0 then raise exception 'FALHOU: sem endereço, fez % chamadas', n; end if;

  -- Com endereço (servidor de hoje): chama a função certa, com o segredo.
  update private.servidor set endereco = 'https://exemplo.invalid';
  perform private.mandar_avisos();
  perform private.chamar_servidor('avisar-time', '{"a":1}');
  if (select count(*) from net.http_request_queue
      where url in ('https://exemplo.invalid/functions/v1/enviar-avisos',
                    'https://exemplo.invalid/functions/v1/avisar-time')
        and headers ? 'x-tatu-segredo'
        and headers->>'x-tatu-segredo' = (select decrypted_secret
              from vault.decrypted_secrets where name = 'avisos_segredo')) <> 2 then
    raise exception 'FALHOU: a chamada não saiu como antes'; end if;

  if has_table_privilege('authenticated', 'private.servidor', 'select')
     or has_function_privilege('authenticated',
          'private.chamar_servidor(text,jsonb,integer)', 'execute')
     or has_function_privilege('anon',
          'private.chamar_servidor(text,jsonb,integer)', 'execute') then
    raise exception 'FALHOU: o app alcança o endereço'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
