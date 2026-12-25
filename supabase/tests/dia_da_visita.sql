-- Testes da #147 (RN-204, RN-206). Rodar DEPOIS da migração 20261225000001:
-- termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); w uuid := gen_random_uuid(); z uuid := gen_random_uuid();
  cli uuid; pro uuid; outro uuid; ped uuid; pl uuid; v uuid; v2 uuid; cod text; j jsonb;
  eu_cli text := jsonb_build_object('sub', u, 'role', 'authenticated')::text;
  eu_pro text := jsonb_build_object('sub', w, 'role', 'authenticated')::text;
  eu_outro text := jsonb_build_object('sub', z, 'role', 'authenticated')::text;
  hoje timestamptz := (((now() at time zone 'America/Sao_Paulo')::date)::timestamp
                       + interval '9 hours') at time zone 'America/Sao_Paulo';
  esperado text; veio text; caso text;
begin
  insert into auth.users (id, email) values (u, 'teste-147@exemplo.com'),
    (w, 'pro-147@exemplo.com'), (z, 'outro-147@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = w;
  select pessoa_id into outro from public.acessos where auth_id = z;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Luiza Teste', genero = 'mulher' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo) values (cli, 'teste-147', 'fcm');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, modo,
      situacao, latitude, longitude, concluido_em)
    values (cli, pro, 'teste', 'Diarista', 'local', 'concluido', -23.55, -46.63, now())
    returning id into ped;
  insert into public.planos_fixos (cliente_id, profissional_id, pedido_id, endereco,
      profissao, frequencia, visitas_por_semana, dias, horario, status, valor_centavos,
      inicio_periodo)
    values (cli, pro, ped, 'Rua Teste, 1', 'Diarista', 'mensal', 1, array[1], '9:00',
      'ativo', 15000, date_trunc('month', now() at time zone 'America/Sao_Paulo')
        at time zone 'America/Sao_Paulo')
    returning id into pl;
  insert into public.visitas_plano (plano_id, dia) values (pl, hoje) returning id into v;
  insert into public.visitas_plano (plano_id, dia) values (pl, hoje + interval '7 days')
    returning id into v2;
  delete from public.avisos_push;

  -- Quem não é o profissional do plano não mexe na visita.
  foreach caso in array array[eu_cli, eu_outro] loop
    perform set_config('request.jwt.claims', caso, true);
    begin
      perform public.agir_na_visita(v, 'sair');
      r := r || 'outra pessoa saiu; ';
    exception when others then
      if sqlerrm <> 'visita_nao_encontrada' then r := r || 'dono: ' || sqlerrm || '; '; end if;
    end;
  end loop;

  perform set_config('request.jwt.claims', eu_pro, true);
  begin
    perform public.agir_na_visita(v2, 'sair');
    r := r || 'saiu para a visita de outro dia; ';
  exception when others then
    if sqlerrm <> 'visita_outro_dia' then r := r || 'outro dia: ' || sqlerrm || '; '; end if;
  end;
  begin
    perform public.agir_na_visita(v, 'concluir');
    r := r || 'concluiu sem ir; ';
  exception when others then
    if sqlerrm <> 'etapa_invalida' then r := r || 'concluir: ' || sqlerrm || '; '; end if;
  end;

  if public.agir_na_visita(v, 'sair') <> 'ok' or public.agir_na_visita(v, 'sair') <> 'ok' then
    r := r || 'sair; ';
  end if;
  if not private.ocupado(pro) then r := r || 'a caminho e livre; '; end if;
  if public.agir_na_visita(v, 'cheguei') <> 'ok' then r := r || 'cheguei; '; end if;

  -- O código vai só para o cliente.
  j := public.meus_planos() #> '{0,visitas}';
  if j::text ~ '"codigo": "' then r := r || 'profissional viu o código; '; end if;
  perform set_config('request.jwt.claims', eu_cli, true);
  select x ->> 'codigo' into cod from jsonb_array_elements(public.meus_planos() #> '{0,visitas}') x
    where x ->> 'id' = v::text;
  if cod is null then r := r || 'cliente sem código; '; end if;

  perform set_config('request.jwt.claims', eu_pro, true);
  begin
    perform public.agir_na_visita(v, 'ninguem_atende');
    r := r || 'não esperou; ';
  exception when others then
    if sqlerrm <> 'espera_nao_acabou' then r := r || 'espera: ' || sqlerrm || '; '; end if;
  end;
  if public.agir_na_visita(v, 'codigo', 'x') <> 'errado' then r := r || 'errado; '; end if;
  if public.agir_na_visita(v, 'codigo', cod) <> 'ok' then r := r || 'código certo; '; end if;
  if public.agir_na_visita(v, 'concluir') <> 'ok' then r := r || 'concluir; '; end if;
  if (select situacao from public.visitas_plano where id = v) <> 'feita' then r := r || 'não ficou feita; '; end if;
  if private.ocupado(pro) then r := r || 'terminou e segue ocupado; '; end if;

  select string_agg(titulo, ', ' order by id) into veio from public.avisos_push
    where pessoa_id = cli and dados ->> 'tela' = 'plano' and dados ->> 'plano' = pl::text;
  esperado := 'A Luiza está a caminho, A Luiza chegou, A Luiza terminou a visita';
  if veio is distinct from esperado then r := r || 'avisos: ' || coalesce(veio, 'nada') || '; '; end if;

  -- 3 erros bloqueiam, mesmo com o certo depois.
  update public.visitas_plano set situacao = 'a_caminho', chegou_em = now(), saiu_em = now(),
    codigo = '1234', codigo_erros = 0 where id = v;
  perform public.agir_na_visita(v, 'codigo', '0000');
  perform public.agir_na_visita(v, 'codigo', '0000');
  if public.agir_na_visita(v, 'codigo', '0000') <> 'bloqueado'
     or public.agir_na_visita(v, 'codigo', '1234') <> 'bloqueado' then
    r := r || 'não bloqueou; ';
  end if;
  update public.visitas_plano set chegou_em = now() - interval '11 minutes' where id = v;
  perform public.agir_na_visita(v, 'ninguem_atende');
  if (select situacao || ausente from public.visitas_plano where id = v) <> 'nao_vaitrue' then
    r := r || 'ninguém atende; ';
  end if;

  -- A caminho e não consegue mais: "Não vou".
  update public.visitas_plano set situacao = 'a_caminho', chegou_em = null, ausente = false where id = v;
  perform public.nao_vou_visita(v);
  if (select situacao from public.visitas_plano where id = v) <> 'nao_vai' then r := r || 'desistir; '; end if;

  -- O que ficou aberto se fecha sozinho.
  foreach caso in array array['agendada', 'esqueceu', 'sem_codigo', 'agora', 'conta'] loop
    delete from public.abandonos where profissional_id = pro;
    update public.configuracoes set valor = (caso = 'conta')::int where chave = 'plano_falta_conta';
    update public.visitas_plano set
        dia = case when caso = 'agora' then hoje else hoje - interval '1 day' end,
        situacao = case caso when 'esqueceu' then 'em_servico' when 'sem_codigo' then 'a_caminho' else 'agendada' end,
        saiu_em = now() - interval '25 hours',
        chegou_em = case when caso = 'sem_codigo' then now() - interval '24 hours' end
      where id = v;
    perform private.fechar_visitas();
    select situacao || ' ' || (select count(*) from public.abandonos where profissional_id = pro)
      into veio from public.visitas_plano where id = v;
    esperado := case caso when 'agendada' then 'faltou 0' when 'esqueceu' then 'feita 0'
      when 'sem_codigo' then 'nao_vai 0' when 'agora' then 'agendada 0' else 'faltou 1' end;
    if veio <> esperado then r := r || caso || ': ' || veio || '; '; end if;
  end loop;

  -- Posição: vira previsão e avisa uma vez (precisa do PostGIS).
  if exists (select 1 from pg_extension where extname = 'postgis') then
    delete from public.avisos_push;
    update public.visitas_plano set dia = hoje, situacao = 'a_caminho', chegou_em = null,
      chega_em = null, aviso_chegando_em = null where id = v;
    if public.enviar_posicao_visita(v, -23.60, -46.63, 600) not between 5000 and 6000 then r := r || 'metros; '; end if;
    if (select chega_em from public.visitas_plano where id = v) <> now() + interval '10 minutes' then
      r := r || 'previsão; ';
    end if;
    perform public.enviar_posicao_visita(v, -23.5501, -46.63);
    perform public.enviar_posicao_visita(v, -23.5501, -46.63);
    if (select count(*) from public.avisos_push where titulo = 'A Luiza está chegando') <> 1 then
      r := r || 'chegando; ';
    end if;
    perform set_config('request.jwt.claims', eu_outro, true);
    if public.enviar_posicao_visita(v, -23.55, -46.63) is not null then r := r || 'posição de outro; '; end if;
  end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
