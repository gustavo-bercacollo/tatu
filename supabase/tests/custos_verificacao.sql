-- Testes da issue #206. Rodar no SQL Editor DEPOIS da migração
-- 20261216000007: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  p uuid;
  antes bigint := private.custo_verificacao_mes();
  filas bigint;
begin
  if private.config('verif_preco_vida', -1) < 0 then r := r || 'preço da prova de vida; '; end if;
  if private.config('verif_limite_global_dia', -1) < 1 then r := r || 'teto do dia; '; end if;
  if private.config('verif_alerta_mes', -1) <> 5000 then r := r || 'alerta US$ 50; '; end if;

  insert into public.pessoas (nome) values ('Teste Custos') returning id into p;
  insert into public.verificacoes (pessoa_id, tipo, situacao, custo_centavos_usd)
    values (p, 'cpf_receita', 'aprovado', 20), (p, 'cpf_selfie', 'erro', 0);
  if private.custo_verificacao_mes() - antes <> 20 then r := r || 'soma do mês; '; end if;
  if not exists (select 1 from private.custos_verificacao_por_mes
                  where mes = to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM')) then
    r := r || 'consulta por mês; ';
  end if;

  -- Cruzou o limite: o gatilho põe um aviso na fila do pg_net.
  update public.configuracoes set valor = antes + 30 where chave = 'verif_alerta_mes';
  select count(*) into filas from net.http_request_queue;
  insert into public.verificacoes (pessoa_id, tipo, situacao, custo_centavos_usd)
    values (p, 'cpf_selfie', 'aprovado', 20);
  if (select count(*) from net.http_request_queue) <> filas + 1 then r := r || 'alerta não saiu; '; end if;
  -- Já passou: não avisa de novo no mesmo mês.
  insert into public.verificacoes (pessoa_id, tipo, situacao, custo_centavos_usd)
    values (p, 'cpf_selfie', 'aprovado', 20);
  if (select count(*) from net.http_request_queue) <> filas + 1 then r := r || 'alerta repetido; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
