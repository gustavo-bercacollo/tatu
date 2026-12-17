-- Testes da issue #235. Rodar no SQL Editor DEPOIS da migração
-- 20261217000004: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u1 uuid := gen_random_uuid();
  j jsonb;
begin
  insert into auth.users (id, email) values (u1, 'teste-235@exemplo.com');
  perform set_config('request.jwt.claims', json_build_object('sub', u1)::text, true);
  -- Desligada: não conta uso nem pergunta.
  update public.configuracoes set valor = 0 where chave = 'ia_haiku_ligada';
  j := public.ia_preparar('abc');
  if (j ->> 'ligada')::boolean then r := r || 'ligada sem a chave; '; end if;
  -- Ligada: 10 por dia; a 11ª é recusada.
  update public.configuracoes set valor = 1 where chave = 'ia_haiku_ligada';
  for i in 1..10 loop perform public.ia_preparar('t' || i); end loop;
  begin
    perform public.ia_preparar('t11');
    r := r || 'passou de 10 no dia; ';
  exception when others then null;
  end;
  -- Resposta guardada volta sem contar (nem bater no limite).
  perform public.ia_guardar('guardada', array['Encanador']);
  j := public.ia_preparar('guardada');
  if j -> 'guardada' is null then r := r || 'não usou a guardada; '; end if;
  -- O app não guarda resposta (só o servidor).
  if has_function_privilege('authenticated', 'public.ia_guardar(text, text[])', 'execute') then
    r := r || 'app pode guardar; ';
  end if;
  if r <> '' then raise exception 'FALHOU: %', r; end if;
  raise exception 'OK';
end $$;
