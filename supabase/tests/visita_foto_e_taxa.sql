-- Testes da 2ª parte da #147 (RN-40, RN-81, RN-146, RN-204, RN-250). Rodar
-- DEPOIS da migração 20261225000002: termina com erro de propósito, então
-- nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); w uuid := gen_random_uuid();
  cli uuid; pro uuid; ped uuid; pl uuid; v uuid; caminho text; j jsonb; k record;
  eu_cli text := jsonb_build_object('sub', u, 'role', 'authenticated')::text;
  eu_pro text := jsonb_build_object('sub', w, 'role', 'authenticated')::text;
  mes timestamptz := date_trunc('month', now() at time zone 'America/Sao_Paulo')
                       at time zone 'America/Sao_Paulo';
  veio text;
begin
  insert into auth.users (id, email) values (u, 'cli-147b@exemplo.com'), (w, 'pro-147b@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = w;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Luiza Teste', genero = 'mulher' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'cli-147b', 'fcm'), (pro, 'pro-147b', 'fcm');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, modo,
      situacao, latitude, longitude, concluido_em)
    values (cli, pro, 'teste', 'Diarista', 'local', 'concluido', -23.55, -46.63, now())
    returning id into ped;
  insert into public.planos_fixos (cliente_id, profissional_id, pedido_id, endereco,
      profissao, frequencia, visitas_por_semana, dias, horario, status, valor_centavos,
      inicio_periodo, ativado_em)
    values (cli, pro, ped, 'Rua Teste, 1', 'Diarista', 'mensal', 1, array[1], '9:00',
      'ativo', 15000, mes, now() - interval '10 days')
    returning id into pl;
  insert into public.visitas_plano (plano_id, dia, situacao, chegou_em)
    values (pl, now(), 'a_caminho', now() - interval '11 minutes') returning id into v;
  caminho := v || '/foto.jpg';

  -- A pasta: só o profissional, só em serviço.
  perform set_config('request.jwt.claims', eu_pro, true);
  if private.envio_foto_da_visita(caminho) then r := r || 'foto antes do serviço; '; end if;
  update public.visitas_plano set situacao = 'em_servico' where id = v;
  if not private.envio_foto_da_visita(caminho) then r := r || 'não deixou enviar; '; end if;
  perform set_config('request.jwt.claims', eu_cli, true);
  if private.envio_foto_da_visita(caminho) then r := r || 'cliente enviou; '; end if;
  perform set_config('request.jwt.claims', eu_pro, true);

  -- Foto que não existe, de outra pasta ou de outra pessoa não vale.
  insert into storage.objects (bucket_id, name, owner_id) values
    ('visitas', gen_random_uuid() || '/foto.jpg', w::text), ('visitas', v || '/dela.jpg', u::text);
  for veio in select v || '/nada.jpg' union all
      select name from storage.objects where bucket_id = 'visitas' loop
    begin
      perform public.agir_na_visita(v, 'concluir', null, veio);
      r := r || 'aceitou foto errada; ';
      update public.visitas_plano set situacao = 'em_servico' where id = v;
    exception when others then
      if sqlerrm <> 'fotos_invalidas' then r := r || 'foto: ' || sqlerrm || '; '; end if;
    end;
  end loop;

  -- Sem foto: só enquanto houver app antigo.
  update public.configuracoes set valor = 1 where chave = 'plano_foto_obrigatoria';
  begin
    perform public.agir_na_visita(p_visita => v, p_acao => 'concluir');
    r := r || 'concluiu sem foto; ';
  exception when others then
    if sqlerrm <> 'falta_foto' then r := r || 'sem foto: ' || sqlerrm || '; '; end if;
  end;

  insert into storage.objects (bucket_id, name, owner_id) values ('visitas', caminho, w::text);
  if public.agir_na_visita(v, 'concluir', null, caminho) <> 'ok' then r := r || 'concluir; '; end if;
  select situacao, foto, foto_em, cobrado_centavos into k from public.visitas_plano where id = v;
  if (k.situacao, k.foto, k.cobrado_centavos) is distinct from ('feita'::text, caminho, 15000)
     or k.foto_em is null then r := r || 'não guardou: ' || k::text || '; '; end if;
  select corpo into veio from public.avisos_push where titulo = 'A Luiza terminou a visita';
  if veio is distinct from 'Visita do plano fixo · R$ 150. Toque para ver.' then
    r := r || 'aviso: ' || coalesce(veio, 'nada') || '; ';
  end if;

  -- "Ninguém atende": longe não vale; perto, R$ 5 + R$ 1 por km.
  insert into public.visitas_plano (plano_id, dia, situacao, chegou_em, km, metros)
    values (pl, now() - interval '1 day', 'a_caminho', now() - interval '11 minutes', 7.2, 900)
    returning id into v;
  begin
    perform public.agir_na_visita(v, 'ninguem_atende');
    r := r || 'encerrou de longe; ';
  exception when others then
    if sqlerrm <> 'longe_do_endereco' then r := r || 'longe: ' || sqlerrm || '; '; end if;
  end;
  update public.visitas_plano set metros = 80 where id = v;
  perform public.agir_na_visita(v, 'ninguem_atende');
  perform public.agir_na_visita(v, 'ninguem_atende');
  if (select cobrado_centavos from public.visitas_plano where id = v) <> 1200 then r := r || 'taxa; '; end if;
  if (select count(*) from public.ausencias where visita_id = v and cliente_id = cli) <> 1 then r := r || 'ausência; '; end if;
  if not exists (select 1 from public.avisos_push where corpo = 'Você paga só o deslocamento: R$ 12.') then
    r := r || 'aviso da taxa; ';
  end if;

  -- O cliente vê o que cada visita valeu.
  perform set_config('request.jwt.claims', eu_cli, true);
  select x into j from jsonb_array_elements(public.meus_planos() #> '{0,visitas}') x where x ->> 'id' = v::text;
  if (j ->> 'cobrado_centavos', j ->> 'ausente') is distinct from ('1200', 'true') then r := r || 'meus_planos; '; end if;

  -- O mês fecha com as duas; a comissão, só da feita.
  update public.planos_fixos set inicio_periodo = mes - interval '1 month', no_proximo_periodo = 'cancelado' where id = pl;
  update public.visitas_plano set dia = dia - (now() - mes) - interval '2 days' where plano_id = pl;
  perform private.avancar_plano(pl);
  select visitas_feitas, total_centavos, comissao_centavos, visitas into k from public.cobrancas_plano where plano_id = pl;
  if (k.visitas_feitas, k.total_centavos, k.comissao_centavos) is distinct from (1, 16200, 1500) then
    r := r || 'conta do mês: ' || coalesce(k::text, 'nada') || '; ';
  end if;
  if (k.visitas -> 0 ->> 'deslocamento') is distinct from 'true' then r := r || 'deslocamento no mês; '; end if;

  -- Lembretes: um na véspera e um na hora, para os dois.
  update public.planos_fixos set status = 'ativo', encerrado_em = null where id = pl;
  delete from public.visitas_plano where plano_id = pl;
  delete from public.avisos_push;
  insert into public.visitas_plano (plano_id, dia) values (pl, now() + interval '20 hours') returning id into v;
  perform private.lembrar_visitas(); perform private.lembrar_visitas();
  update public.visitas_plano set dia = now() + interval '50 minutes' where id = v;
  perform private.lembrar_visitas(); perform private.lembrar_visitas();
  if (select count(*) from public.avisos_push) <> 4
     or (select count(*) from public.avisos_push where titulo in ('A Luiza vem em 1 hora', 'Visita em 1 hora')) <> 2
     or (select count(*) from public.avisos_push where pessoa_id = pro and dados ->> 'tela' = 'plano_profissional') <> 2 then
    r := r || 'lembretes: ' || (select string_agg(titulo, ', ') from public.avisos_push) || '; ';
  end if;
  -- Plano confirmado agora: o lembrete vencido não sai.
  delete from public.avisos_push;
  update public.planos_fixos set ativado_em = now() where id = pl;
  update public.visitas_plano set lembretes = '{}' where id = v;
  perform private.lembrar_visitas();
  if exists (select 1 from public.avisos_push) then r := r || 'lembrete atrasado; '; end if;

  -- A distância é a da saída (precisa do PostGIS).
  if exists (select 1 from pg_extension where extname = 'postgis') then
    perform set_config('request.jwt.claims', eu_pro, true);
    update public.visitas_plano set situacao = 'a_caminho', saiu_em = now() where id = v;
    perform public.enviar_posicao_visita(v, -23.60, -46.63);
    -- A 5,5 km, uns 13 minutos a 25 km/h: ainda não é "está chegando".
    select extract(epoch from chega_em - now()) / 60 as minutos, aviso_chegando_em
      into k from public.visitas_plano where id = v;
    if k.minutos not between 10 and 17 or k.aviso_chegando_em is not null then
      r := r || 'previsão: ' || k::text || '; ';
    end if;
    perform public.enviar_posicao_visita(v, -23.5501, -46.63);
    select round(km, 1) as km, metros into k from public.visitas_plano where id = v;
    if not exists (select 1 from public.visitas_plano where id = v and aviso_chegando_em is not null) then
      r := r || 'não avisou que está chegando; ';
    end if;
    if k.km not between 5 and 6 or k.metros > 50 then r := r || 'distância: ' || k::text || '; '; end if;
    update public.visitas_plano set chegou_em = now(), chega_em = null where id = v;
    perform public.enviar_posicao_visita(v, -23.56, -46.63);
    select metros, chega_em into k from public.visitas_plano where id = v;
    if k.metros < 1000 or k.chega_em is not null then r := r || 'na porta: ' || k::text || '; '; end if;
  end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
