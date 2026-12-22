-- Permissões das funções de verificação (20261222000004). Só lê.
do $$
declare t record;
begin
  for t in select * from (values
    ('pessoas', 'cpf', 'select'), ('pessoas', 'nascimento', 'select'),
    ('pessoas', 'id', 'select'), ('pessoas', 'nome', 'select'),
    ('pessoas', 'cpf', 'update'), ('pessoas', 'nascimento', 'update'),
    ('pessoas', 'nome', 'update'),
    ('profissionais', 'pessoa_id', 'select'),
    ('profissionais', 'verificacao', 'select'),
    ('profissionais', 'verificacao', 'update'),
    ('profissionais', 'online', 'update'),
    ('configuracoes', 'chave', 'select'), ('configuracoes', 'valor', 'select'),
    ('decisoes_revisao', 'pessoa_id', 'select'),
    ('decisoes_revisao', 'decisao', 'select'),
    ('decisoes_revisao', 'decidido_em', 'select')
  ) v(tabela, coluna, acao) loop
    if not has_column_privilege('service_role', 'public.' || t.tabela, t.coluna, t.acao) then
      raise exception 'falta % em %.%', t.acao, t.tabela, t.coluna;
    end if;
  end loop;
  -- O app continua sem poder gravar o CPF direto.
  if has_column_privilege('authenticated', 'public.pessoas', 'cpf', 'update')
     or has_column_privilege('anon', 'public.pessoas', 'cpf', 'select') then
    raise exception 'permissão demais em pessoas.cpf';
  end if;
  raise exception 'RESULTADO: tudo certo';
end $$;
