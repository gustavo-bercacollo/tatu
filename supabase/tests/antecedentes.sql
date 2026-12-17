-- Testes da issue #204. Rodar no SQL Editor DEPOIS da migração
-- 20261216000008: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  p uuid;
begin
  if private.config('verif_antecedentes_ligado', -1) <> 0 then r := r || 'deveria estar desligado; '; end if;
  if not exists (select 1 from cron.job where jobname = 'tatu-renovar-antecedentes') then
    r := r || 'agendamento; ';
  end if;
  insert into public.pessoas (nome, cpf, nascimento)
    values ('Teste Antecedentes', '00000000191', '1990-01-01') returning id into p;
  insert into public.profissionais (pessoa_id, verificacao) values (p, 'aprovada');

  -- Desligado: ninguém para renovar.
  if jsonb_array_length(public.antecedentes_a_renovar()) <> 0 then r := r || 'renovou desligado; '; end if;

  -- Ligado: o aprovado sem certidão entra na lista.
  update public.configuracoes set valor = 1 where chave = 'verif_antecedentes_ligado';
  if not exists (select 1 from jsonb_array_elements(public.antecedentes_a_renovar()) e
                  where e ->> 'pessoa_id' = p::text) then
    r := r || 'aprovado sem certidão fora da lista; ';
  end if;
  -- Com certidão "nada consta" recente: sai da lista.
  insert into public.verificacoes (pessoa_id, tipo, situacao) values (p, 'antecedentes', 'aprovado');
  if exists (select 1 from jsonb_array_elements(public.antecedentes_a_renovar()) e
              where e ->> 'pessoa_id' = p::text) then
    r := r || 'renovou antes de 12 meses; ';
  end if;

  -- Antecedentes nunca aparecem para a própria pessoa (RLS).
  if not exists (select 1 from pg_policies where tablename = 'verificacoes'
                  and qual like '%antecedentes%') then
    r := r || 'RLS dos antecedentes; ';
  end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
