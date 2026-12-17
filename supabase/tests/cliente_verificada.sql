-- Testes da issue #203. Rodar no SQL Editor DEPOIS da migração
-- 20261216000009: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  p uuid;
  u uuid := gen_random_uuid();
begin
  insert into auth.users (id, email) values (u, 'teste-203@exemplo.com');
  -- O gatilho do login já cria a pessoa e o acesso.
  select pessoa_id into p from public.acessos where auth_id = u;
  perform set_config('request.jwt.claims', json_build_object('sub', u)::text, true);
  if public.minha_identidade_verificada() then r := r || 'verificada sem selfie; '; end if;
  insert into public.verificacoes (pessoa_id, tipo, situacao) values (p, 'cpf_selfie', 'recusado_corrigivel');
  if public.minha_identidade_verificada() then r := r || 'selfie ruim conta; '; end if;
  insert into public.verificacoes (pessoa_id, tipo, situacao) values (p, 'cpf_selfie', 'aprovado');
  if not public.minha_identidade_verificada() then r := r || 'selfie aprovada não conta; '; end if;
  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
