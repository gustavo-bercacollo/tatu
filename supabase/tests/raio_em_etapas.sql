-- Testes da issue #175. Rodar no SQL Editor DEPOIS da migração
-- 20261215000002: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  seg integer := private.config('raio_etapa_segundos', 30);
begin
  if private.raio_etapas() <> array[2, 5, 10, 20] then
    r := r || 'etapas não são 2, 5, 10, 20; ';
  end if;

  -- A busca começa na etapa mais perto e cresce a cada etapa.
  if private.raio_da_busca(now()) <> 2000 then r := r || 'etapa 1 não é 2 km; '; end if;
  if private.raio_da_busca(now() - make_interval(secs => seg + 1)) <> 5000 then
    r := r || 'etapa 2 não é 5 km; '; end if;
  if private.raio_da_busca(now() - make_interval(secs => 2 * seg + 1)) <> 10000 then
    r := r || 'etapa 3 não é 10 km; '; end if;
  if private.raio_da_busca(now() - make_interval(secs => 3 * seg + 1)) <> 20000 then
    r := r || 'etapa 4 não é 20 km; '; end if;
  if private.raio_da_busca(now() - interval '1 day') <> 20000 then
    r := r || 'depois da última etapa não fica em 20 km; '; end if;

  -- Quem escolheu 5 km não recebe a 10 km (nem na última etapa).
  if private.alcance_m(now() - interval '1 day', 5) <> 5000 then
    r := r || 'região de 5 km passou de 5 km; '; end if;
  -- Quem escolheu 20 km recebe em todas as etapas.
  if private.alcance_m(now(), 20) <> 2000
     or private.alcance_m(now() - make_interval(secs => seg + 1), 20) <> 5000
     or private.alcance_m(now() - make_interval(secs => 2 * seg + 1), 20) <> 10000
     or private.alcance_m(now() - make_interval(secs => 3 * seg + 1), 20) <> 20000 then
    r := r || 'região de 20 km não acompanha as etapas; '; end if;
  -- Ninguém recebe além da etapa de agora.
  if private.alcance_m(now(), 10) <> 2000 then
    r := r || 'passou da etapa de agora; '; end if;
  -- Ninguém recebe além de 20 km.
  if private.alcance_m(now() - interval '1 day', 50) <> 20000 then
    r := r || 'passou de 20 km; '; end if;

  -- Escolha antiga vai para a opção acima.
  if private.regiao_valida(3) <> 5 or private.regiao_valida(15) <> 20
     or private.regiao_valida(2) <> 2 or private.regiao_valida(30) <> 20 then
    r := r || 'região antiga não foi para a opção acima; '; end if;
  if exists (select 1 from public.profissionais
             where raio_km <> all(private.raio_etapas())) then
    r := r || 'ainda há região fora das opções; '; end if;

  -- Deslocamento: 20 km dá R$ 25 (teto); 8 km dá R$ 13; visita menor vale.
  if private.taxa_deslocamento(20, 0) <> 2500 then r := r || 'taxa de 20 km não é R$ 25; '; end if;
  if private.taxa_deslocamento(30, 0) <> 2500 then r := r || 'taxa passou do teto; '; end if;
  if private.taxa_deslocamento(8, 0) <> 1300 then r := r || 'taxa de 8 km não é R$ 13; '; end if;
  if private.taxa_deslocamento(20, 1000) <> 1000 then r := r || 'visita menor não valeu; '; end if;

  -- As funções usam os números novos.
  if pg_get_functiondef('private.distribuir_agora(uuid)'::regprocedure)
       not like '%alcance_m(d.criado_em, f.raio_km)%' then r := r || 'distribuir_agora; '; end if;
  if pg_get_functiondef('private.perto_de_mim_calculo(double precision, double precision)'::regprocedure)
       like '%3000.0%' then r := r || 'perto_de_mim ainda com 3 km; '; end if;
  if (public.configuracoes_publicas() ->> 'raio_etapa_4_km')::int <> 20 then
    r := r || 'app não recebe as etapas; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
