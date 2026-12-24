-- #336, com o relógio adiantado e o agendador DE VERDADE da sandbox: ninguém
-- chama confirmar_sozinho aqui. Os textos dos pedidos marcam cada caso.
\set ON_ERROR_STOP 1
do $$
declare cli uuid; pro uuid; x uuid;
begin
  select pessoa_id into strict pro from public.profissionais;
  select id into strict cli from public.pessoas where id <> pro;
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-2h-a', 'fcm'), (pro, 'teste-2h-b', 'fcm');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em) values
    (cli, pro, '2h passou', 'Encanador', 'aguardando_confirmacao', now() - interval '121 minutes'),
    (cli, pro, '2h quase', 'Encanador', 'aguardando_confirmacao', now() - interval '118 minutes 30 seconds');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, profissional_concluiu_em)
    values (cli, pro, '2h retorno', 'Encanador', 'aguardando_confirmacao', now() - interval '3 hours') returning id into x;
  insert into public.retornos (pedido_id, cliente_id, profissional_id, motivo, situacao, retido, valor_centavos)
    values (x, cli, pro, 'Ficou mal feito', 'aguardando', true, 15000);
end $$;
create temp view ver as select descricao, situacao, confirmado_sozinho,
  date_trunc('second', concluido_em - profissional_concluiu_em) as demorou
  from public.pedidos where descricao like '2h %' order by 1;
\echo == logo depois de criar
select * from ver;
select pg_sleep(70);
\echo == 70 segundos depois
select * from ver;
do $$ begin
  if not (select situacao = 'concluido' and confirmado_sozinho from ver where descricao = '2h passou')
     or (select situacao from ver where descricao = '2h quase') <> 'aguardando_confirmacao'
  then raise exception 'FALHOU na 1a conferencia'; end if; end $$;
select pg_sleep(95);
\echo == mais 95 segundos (o "quase" completou 2 horas)
select * from ver;
\echo == avisos criados
select titulo, corpo, count(*) from public.avisos_push where titulo like 'Serviço de % confirmado' group by 1, 2 order by 1;
do $$ begin
  if not (select situacao = 'concluido' and confirmado_sozinho from ver where descricao = '2h quase')
     or (select situacao from ver where descricao = '2h retorno') <> 'aguardando_confirmacao'
     or (select count(*) from public.avisos_push where titulo like 'Serviço de % confirmado') <> 4
  then raise exception 'FALHOU na 2a conferencia'; end if; end $$;
\echo RESULTADO: tudo certo
