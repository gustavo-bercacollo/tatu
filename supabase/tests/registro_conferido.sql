-- Testes da issue #176. Rodar no SQL Editor DEPOIS da migração
-- 20261215000001: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  r text := '';
  p public.profissoes_do_profissional;
  s text;
  n text;
begin
  -- Nomes: o mesmo conjunto do app (gênero, "(a)", acento).
  foreach n in array array['Advogado', 'Advogada', 'Advogado(a)', 'PERSONAL TRAINER',
      'Psicóloga', 'Corretor de imóveis', 'Médico veterinário', 'Frete e mudança'] loop
    if not exists (select 1 from public.profissoes_reguladas
                   where nome = private.normalizar_profissao(n)) then
      r := r || n || ' deveria ser regulada; ';
    end if;
  end loop;
  foreach n in array array['Encanador', 'Encanadora', 'Eletricista', 'Pintor',
      'Diarista', 'Designer'] loop
    if exists (select 1 from public.profissoes_reguladas
               where nome = private.normalizar_profissao(n)) then
      r := r || n || ' não é regulada; ';
    end if;
  end loop;

  -- REGULADA, sem registro nenhum: fica de fora (a brecha).
  p.profissao := 'Personal trainer'; p.registro_conselho := null; p.registro_numero := null;
  foreach s in array array['em_analise','nao_encontrada','pausada'] loop
    p.situacao := s;
    if private.profissao_recebe(p) then
      r := r || 'regulada sem registro (' || s || ') não pode receber; ';
    end if;
  end loop;
  -- REGULADA, com registro: só liberada vale.
  p.registro_conselho := 'CREF'; p.registro_numero := '012345';
  foreach s in array array['em_analise','nao_encontrada','pausada'] loop
    p.situacao := s;
    if private.profissao_recebe(p) then
      r := r || 'regulada com registro (' || s || ') não pode receber; ';
    end if;
  end loop;
  p.situacao := 'liberada';
  if not private.profissao_recebe(p) then r := r || 'regulada liberada deveria receber; '; end if;

  -- COMUM, sem registro: continua valendo (menos pausada).
  p.profissao := 'Encanador'; p.registro_conselho := null; p.registro_numero := null;
  foreach s in array array['em_analise','liberada','nao_encontrada'] loop
    p.situacao := s;
    if not private.profissao_recebe(p) then
      r := r || 'comum sem registro (' || s || ') deveria receber; ';
    end if;
  end loop;
  p.situacao := 'pausada';
  if private.profissao_recebe(p) then r := r || 'comum pausada não pode receber; '; end if;

  -- As funções passaram a usar o filtro novo.
  if pg_get_functiondef('private.distribuir_agora(uuid)'::regprocedure)
       not like '%profissao_recebe%' then r := r || 'distribuir_agora; '; end if;
  if pg_get_functiondef('private.perto_de_mim_calculo(double precision, double precision)'::regprocedure)
       not like '%profissao_recebe%' then r := r || 'perto_de_mim_calculo; '; end if;
  if pg_get_functiondef('private.a_distancia_calculo(text)'::regprocedure)
       not like '%profissao_recebe%' then r := r || 'a_distancia_calculo; '; end if;
  if pg_get_functiondef('private.distribuir_agora(uuid)'::regprocedure)
       like '%<> ''pausada''%' then r := r || 'filtro antigo ficou; '; end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
