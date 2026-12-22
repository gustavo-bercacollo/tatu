-- 22/12/2026 (RN-111, RN-357): as Edge Functions `verificar-identidade` e
-- `renovar-antecedentes` rodam como service_role, que só tinha permissão em
-- `verificacoes`. Sem ler `pessoas`, o CPF guardado "não batia" sempre; sem
-- gravar, o CPF novo era aprovado e o antigo continuava na conta, travado.
-- Aqui, só as colunas que as funções usam.
begin;
grant select (id, cpf, nascimento, nome), update (cpf, nascimento, nome)
  on public.pessoas to service_role;
grant select (pessoa_id, verificacao), update (verificacao, online)
  on public.profissionais to service_role;
grant select (chave, valor) on public.configuracoes to service_role;
grant select (pessoa_id, decisao, decidido_em)
  on public.decisoes_revisao to service_role;

-- Contas aprovadas enquanto a gravação falhava ficaram sem a data de
-- nascimento: a aprovação deixa de valer e o app pede os dois de novo.
update public.verificacoes v set
  situacao = 'erro',
  resultado = v.resultado || '{"falha": "nao_guardou"}'::jsonb
from public.pessoas p
where p.id = v.pessoa_id and v.tipo = 'cpf_receita'
  and v.situacao = 'aprovado' and not (v.resultado ? 'pela')
  and p.nascimento is null;
commit;
