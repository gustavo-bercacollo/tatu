-- Testes dos limites de uso (docs/seguranca/limites-de-uso.md, seção 8).
-- Rodar no SQL Editor DEPOIS da migração 20261210000005: tudo roda num
-- bloco que termina com erro de propósito, então nada fica gravado. A
-- mensagem do erro é o resultado ("OK: ..." ou "FALHOU: ...").
do $$
declare
  eu uuid;
  outro uuid;
  r text := '';
  falhas int := 0;
  codigo text;
  detalhe text;
  i int;
  aberto_antes int;
  passo int := 0;

  -- Muda quem está "logado" nesta transação.
begin
  select a.pessoa_id into eu from public.acessos a limit 1;
  select a.pessoa_id into outro from public.acessos a where a.pessoa_id <> eu limit 1;

  passo := 1;
  -- 1. Contador: até o número passa; um a mais é recusado com código e
  --    libera_em; ação recusada não conta; outra chave não é afetada.
  for i in 1..3 loop
    perform private.checar_limite('teste', 'a', 3, 60, 'muitas_acoes');
    perform private.contar_uso('teste', 'a');
  end loop;
  begin
    perform private.checar_limite('teste', 'a', 3, 60, 'muitas_acoes');
    r := r || 'FALHOU 1 (passou do limite); '; falhas := falhas + 1;
  exception when sqlstate 'PT429' then
    get stacked diagnostics codigo = message_text, detalhe = pg_exception_detail;
    if codigo <> 'muitas_acoes' or (detalhe::jsonb->>'libera_em') is null then
      r := r || 'FALHOU 1 (código/libera_em: ' || codigo || ' ' || detalhe || '); ';
      falhas := falhas + 1;
    end if;
  end;
  if (select count(*) from private.limites_uso where acao = 'teste' and chave = 'a') <> 3 then
    r := r || 'FALHOU 1 (recusada contou); '; falhas := falhas + 1;
  end if;
  perform private.checar_limite('teste', 'b', 3, 60, 'muitas_acoes');

  passo := 2;
  -- 2. Depois da janela passa de novo.
  update private.limites_uso set em = now() - interval '2 minutes'
    where acao = 'teste' and chave = 'a';
  perform private.checar_limite('teste', 'a', 3, 60, 'muitas_acoes');

  passo := 3;
  -- 3. "No dia": libera à meia-noite de Brasília.
  for i in 1..2 loop
    perform private.contar_uso('teste_dia', 'a');
  end loop;
  begin
    perform private.checar_limite('teste_dia', 'a', 2, 0, 'mensagens_do_dia');
    r := r || 'FALHOU 3; '; falhas := falhas + 1;
  exception when sqlstate 'PT429' then
    get stacked diagnostics detalhe = pg_exception_detail;
    if (detalhe::jsonb->>'libera_em')::timestamptz
       <> private.inicio_do_dia() + interval '1 day' then
      r := r || 'FALHOU 3 (hora: ' || detalhe || '); '; falhas := falhas + 1;
    end if;
  end;

  passo := 4;
  -- 4. Pedidos abertos (RN-346): com a pessoa "logada", o 4º aberto é
  --    recusado; outra pessoa não é afetada.
  perform set_config('request.jwt.claims', json_build_object('sub',
    (select auth_id from public.acessos where pessoa_id = eu limit 1))::text, true);
  select count(*) into aberto_antes from public.pedidos
    where cliente_id = eu and situacao not in ('concluido', 'cancelado', 'sem_acordo');
  update public.configuracoes set valor = 100 where chave = 'limite_pedidos_hora';
  begin
    for i in (aberto_antes + 1)..4 loop
      insert into public.pedidos (cliente_id, descricao, profissao, modo)
        values (eu, 'teste', 'Encanador', 'distancia');
    end loop;
    r := r || 'FALHOU 4 (aceitou o 4º aberto); '; falhas := falhas + 1;
  exception when sqlstate 'PT429' then
    get stacked diagnostics codigo = message_text;
    if codigo <> 'pedidos_abertos' then
      r := r || 'FALHOU 4 (' || codigo || '); '; falhas := falhas + 1;
    end if;
  end;

  passo := 5;
  -- 5. 5 pedidos por hora (RN-248): o 6º é recusado com libera_em.
  update public.configuracoes set valor = 100 where chave = 'limite_pedidos_abertos';
  update public.configuracoes set valor = 5 where chave = 'limite_pedidos_hora';
  delete from private.limites_uso where acao = 'pedido';
  for i in 1..5 loop
    insert into public.pedidos (cliente_id, descricao, profissao, modo)
      values (eu, 'teste', 'Encanador', 'distancia');
  end loop;
  begin
    insert into public.pedidos (cliente_id, descricao, profissao, modo)
      values (eu, 'teste', 'Encanador', 'distancia');
    r := r || 'FALHOU 5 (aceitou o 6º); '; falhas := falhas + 1;
  exception when sqlstate 'PT429' then
    get stacked diagnostics codigo = message_text, detalhe = pg_exception_detail;
    if codigo <> 'muitos_pedidos' or (detalhe::jsonb->>'libera_em') is null then
      r := r || 'FALHOU 5 (' || codigo || '); '; falhas := falhas + 1;
    end if;
  end;
  if (select count(*) from private.limites_uso where acao = 'pedido') <> 5 then
    r := r || 'FALHOU 5 (contagem); '; falhas := falhas + 1;
  end if;

  passo := 6;
  -- 6. O servidor sozinho (sem pessoa logada) nunca é recusado.
  perform set_config('request.jwt.claims',
    '{"sub": "00000000-0000-0000-0000-000000000000"}', true);
  if private.minha_pessoa() is not null then
    r := r || 'FALHOU 6 (ainda logado); '; falhas := falhas + 1;
  end if;
  for i in 1..3 loop
    insert into public.pedidos (cliente_id, descricao, profissao, modo)
      values (eu, 'teste servidor', 'Encanador', 'distancia');
  end loop;

  passo := 7;
  -- 7. Chave única (RN-352): o mesmo toque não cria dois pedidos.
  perform set_config('request.jwt.claims', json_build_object('sub',
    (select auth_id from public.acessos where pessoa_id = outro limit 1))::text, true);
  perform set_config('tatu.chave', '11111111-1111-1111-1111-111111111111', true);
  insert into public.pedidos (cliente_id, descricao, profissao, modo)
    values (outro, 'teste chave', 'Encanador', 'distancia');
  begin
    insert into public.pedidos (cliente_id, descricao, profissao, modo)
      values (outro, 'teste chave', 'Encanador', 'distancia');
    r := r || 'FALHOU 7 (criou dois); '; falhas := falhas + 1;
  exception when unique_violation then
    null;
  end;
  perform set_config('tatu.chave', '', true);

  passo := 8;
  -- 8. Código por e-mail (RN-345): 3 a cada 15 min.
  for i in 1..3 loop
    if not (public.contar_codigo_email('teste@exemplo.com')->>'ok')::boolean then
      r := r || 'FALHOU 8 (' || i || 'º recusado); '; falhas := falhas + 1;
    end if;
  end loop;
  if (public.contar_codigo_email('Teste@exemplo.com ')->>'ok')::boolean
     or public.contar_codigo_email('teste@exemplo.com')->>'libera_em' is null then
    r := r || 'FALHOU 8 (4º passou); '; falhas := falhas + 1;
  end if;
  if not (public.contar_codigo_email('outra@exemplo.com')->>'ok')::boolean then
    r := r || 'FALHOU 8 (outro e-mail); '; falhas := falhas + 1;
  end if;

  passo := 9;
  -- 9. Limite geral: 301ª chamada no minuto da mesma conta é recusada.
  begin
    for i in 1..301 loop
      perform private.contar_minuto('conta:teste', 300);
    end loop;
    r := r || 'FALHOU 9; '; falhas := falhas + 1;
  exception when sqlstate 'PT429' then
    get stacked diagnostics codigo = message_text;
    if codigo <> 'muitas_acoes' then
      r := r || 'FALHOU 9 (' || codigo || '); '; falhas := falhas + 1;
    end if;
  end;

  passo := 10;
  -- 10. Segurança nunca é limitada: as funções de segurança não têm
  --     gatilho de limite (nenhuma tabela delas tem "limitar_").
  if exists (select 1 from pg_trigger t join pg_class c on c.oid = t.tgrelid
             where t.tgname like 'limitar_%'
               and c.relname in ('alertas_seguranca', 'compartilhamentos')) then
    r := r || 'FALHOU 10; '; falhas := falhas + 1;
  end if;

  if falhas = 0 then
    raise exception 'OK: todos os testes passaram (nada foi gravado).';
  else
    raise exception 'FALHOU (%): %', falhas, r;
  end if;
exception when sqlstate 'P0001' then
  raise;
when others then
  raise exception 'ERRO no passo %: % %', passo, sqlstate, sqlerrm;
end $$;
