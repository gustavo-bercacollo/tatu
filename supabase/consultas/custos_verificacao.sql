-- #206: consultas e custo da verificação por mês (rodar no SQL Editor).
-- O custo vem do que cada consulta gravou; no modo de teste é sempre 0.
select * from private.custos_verificacao_por_mes;

-- Total do mês atual e o valor do alerta (US$).
select round(private.custo_verificacao_mes() / 100.0, 2) as custo_mes_usd,
       round(private.config('verif_alerta_mes', 5000) / 100.0, 2) as alerta_usd;
