-- Testes da issue #198. Rodar no SQL Editor DEPOIS da migração
-- 20261216000001: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  a uuid := (select pessoa_id from public.acessos limit 1); -- pessoa com login
  b uuid := gen_random_uuid();
  j jsonb;
  n integer;
begin
  if a is null then raise exception 'FALHOU: precisa de uma conta com login'; end if;
  delete from public.verificacoes where pessoa_id = a; -- desfeito no fim
  insert into public.pessoas (id) values (b);
  insert into public.verificacoes (pessoa_id, tipo, situacao, custo_centavos_usd) values
    (a, 'cpf_receita', 'aprovado', 20),
    (a, 'antecedentes', 'aprovado', 20),
    (b, 'cpf_receita', 'recusado_corrigivel', 20);

  -- A pessoa "a" logada: vê só a própria, sem antecedentes.
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select auth_id from public.acessos where pessoa_id = a limit 1),
                      'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into n from public.verificacoes;
  if n <> 1 then r := r || 'deveria ver 1 linha (sem antecedentes e sem a de outra pessoa), viu ' || n || '; '; end if;

  j := public.verificacao_preparar('cpf_receita');
  if (j->>'ja_aprovado')::boolean is not true then r := r || 'cpf_receita já aprovado; '; end if;
  if (j->>'limite_atingido')::boolean then r := r || 'limite não atingido com 2 hoje; '; end if;
  if (j->>'preco')::int <> 20 then r := r || 'preço 20; '; end if;
  j := public.verificacao_preparar('cpf_selfie');
  if (j->>'ja_aprovado')::boolean then r := r || 'cpf_selfie não aprovado; '; end if;

  begin
    insert into public.verificacoes (pessoa_id, tipo, situacao) values (a, 'cpf_receita', 'aprovado');
    r := r || 'app não pode gravar; ';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.verificacao_preparar('antecedentes');
    r := r || 'antecedentes não se pede pelo app; ';
  exception when others then null;
  end;
  reset role;

  -- Limite do dia (5): com 5 hoje, atingido.
  insert into public.verificacoes (pessoa_id, tipo, situacao)
    select a, 'cpf_selfie', 'duvida' from generate_series(1, 3);
  insert into public.verificacoes (pessoa_id, tipo, situacao) values (a, 'cpf_selfie', 'erro');
  set local role authenticated;
  j := public.verificacao_preparar('cpf_selfie');
  if (j->>'limite_atingido')::boolean is not true then r := r || 'limite atingido com 5 (erro não conta); '; end if;
  reset role;

  if exists (select 1 from public.configuracoes where chave = 'verif_antecedentes_ligado' and valor <> 0) then
    r := r || 'antecedentes começam desligados; ';
  end if;

  if r = '' then raise exception 'OK'; else raise exception 'FALHOU: %', r; end if;
end $$;
