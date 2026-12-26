-- Testes do limite de 2 dias por semana (#147, RN-145). Rodar DEPOIS da
-- migração 20261226000001: termina com erro de propósito, então nada fica
-- gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); w uuid := gen_random_uuid(); z uuid := gen_random_uuid();
  cli uuid; pro uuid; outro uuid; ped uuid; pl uuid; conv uuid; n int; dias date[];
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  seg date := date_trunc('week', (now() at time zone 'America/Sao_Paulo'))::date;
  d1 date; d2 date;  -- dois dias desta semana que não são hoje
  sit text;
begin
  select min(x), max(x) into d1, d2 from (
    select seg + i as x from generate_series(0, 6) i
    where seg + i <> hoje order by 1 limit 2) y;
  insert into auth.users (id, email) values (u, 'cli-lim@exemplo.com'),
    (w, 'pro-lim@exemplo.com'), (z, 'outro-lim@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = w;
  select pessoa_id into outro from public.acessos where auth_id = z;
  update public.pessoas set nome = 'Ana Teste' where id = cli;
  update public.pessoas set nome = 'Luiza Teste' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');

  -- Nada ainda: cabe.
  if not private.cabe_na_semana(cli, pro, hoje) then r := r || 'vazio não coube; '; end if;

  -- Dois atendimentos no mesmo dia, em endereços diferentes: 1 dia só.
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, bairro, chegou_em, concluido_em)
    select cli, pro, 'a', 'Diarista', 'local', 'concluido', b,
           private.no_dia(d1, 10), private.no_dia(d1, 12)
    from unnest(array['Centro', 'Gonzaga']) b;
  dias := private.dias_na_semana(cli, pro, hoje);
  if dias <> array[d1] then r := r || 'mesmo dia: ' || dias::text || '; '; end if;
  if not private.cabe_na_semana(cli, pro, hoje) then r := r || '1 dia não coube; '; end if;

  -- Não contam: cancelado, à distância, outra semana e outro cliente.
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, chegou_em) values
    (cli, pro, 'b', 'Diarista', 'local', 'cancelado', private.no_dia(d2, 10)),
    (cli, pro, 'c', 'Diarista', 'distancia', 'concluido', private.no_dia(d2, 10)),
    (cli, pro, 'd', 'Diarista', 'local', 'concluido', private.no_dia(seg - 1, 23)),
    (cli, pro, 'e', 'Diarista', 'local', 'concluido', private.no_dia(seg + 7, 0)),
    (outro, pro, 'f', 'Diarista', 'local', 'concluido', private.no_dia(d2, 10));
  dias := private.dias_na_semana(cli, pro, hoje);
  if dias <> array[d1] then r := r || 'não deviam contar: ' || dias::text || '; '; end if;

  -- 2º dia em outro endereço: chegou ao limite.
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, bairro, chegou_em)
    values (cli, pro, 'g', 'Diarista', 'local', 'concluido', 'Embaré',
            private.no_dia(d2, 10)) returning id into ped;
  if private.cabe_na_semana(cli, pro, hoje) then r := r || '3º dia coube; '; end if;
  if not private.cabe_na_semana(cli, pro, d2) then r := r || 'mesmo dia bloqueado; '; end if;
  if not private.cabe_na_semana(outro, pro, hoje) then r := r || 'outro cliente bloqueado; '; end if;

  -- "Pedir de novo": a folha diz o motivo e o pedido direto é recusado.
  update public.pessoas set situacao = 'ativa' where id = pro;
  update public.profissionais set online = true, raio_km = 20,
      posicao = extensions.st_setsrid(extensions.st_makepoint(-46.63, -23.55), 4326)::extensions.geography
    where pessoa_id = pro;
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro)
    on conflict (cliente_id, profissional_id) do update set cliente_id = excluded.cliente_id
    returning id into conv;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', u, 'role', 'authenticated')::text, true);
  sit := public.da_para_chamar(conv, -23.55, -46.63) ->> 'situacao';
  if sit is distinct from 'limite' then r := r || 'folha: ' || coalesce(sit, 'nulo') || '; '; end if;
  sit := public.da_para_chamar(conv, null, null) ->> 'situacao';
  if sit = 'limite' then r := r || 'à distância limitado; '; end if;
  begin
    perform public.criar_pedido('Diarista', 'de novo', 'local', 'Centro', 'Rua T, 1', '',
      -23.55, -46.63, gen_random_uuid(), conv);
    r := r || 'pedido direto passou; ';
  exception when others then
    if sqlerrm <> 'limite_da_semana' then r := r || 'pedido direto: ' || sqlerrm || '; '; end if;
  end;

  -- Busca normal: quem chegou ao limite não recebe; o mesmo chamado de
  -- outro cliente chega.
  insert into public.profissoes_do_profissional (profissional_id, profissao, ativa, modo)
    values (pro, 'Diarista', true, 'local');
  insert into public.pedidos (cliente_id, descricao, profissao, modo, situacao,
      latitude, longitude) values
    (cli, 'busca', 'Diarista', 'local', 'buscando', -23.55, -46.63) returning id into ped;
  perform private.distribuir_agora(ped);
  select count(*) into n from public.chamados where pedido_id = ped and profissional_id = pro;
  if n <> 0 then r := r || 'recebeu além do limite; '; end if;
  update public.pedidos set situacao = 'cancelado' where id = ped;
  insert into public.pedidos (cliente_id, descricao, profissao, modo, situacao,
      latitude, longitude) values
    (outro, 'busca', 'Diarista', 'local', 'buscando', -23.55, -46.63) returning id into ped;
  perform private.distribuir_agora(ped);
  select count(*) into n from public.chamados where pedido_id = ped and profissional_id = pro;
  if n <> 1 then r := r || 'outro cliente não chegou; '; end if;

  -- O dia do retorno conta (e nada aqui o impede de ser marcado).
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, situacao, chegou_em)
    values (outro, pro, 'h', 'Diarista', 'local', 'concluido', private.no_dia(seg - 7, 10))
    returning id into ped;
  insert into public.retornos (pedido_id, cliente_id, profissional_id, descricao,
      retido, situacao, marcado_para)
    values (ped, outro, pro, 'voltou', false, 'marcado', private.no_dia(hoje, 8));
  if not hoje = any(private.dias_na_semana(outro, pro, hoje)) then
    r := r || 'retorno não contou; ';
  end if;

  -- Plano de quinta e sexta na semana cheia: começa na seguinte, que já tem
  -- 1 dia; então 1 visita nela e a outra na próxima. Nunca passa de 2.
  insert into public.planos_fixos (cliente_id, profissional_id, endereco, profissao,
      frequencia, visitas_por_semana, dias, horario, status, valor_centavos)
    values (cli, pro, 'Rua Teste, 1', 'Diarista', 'semanal', 2, array[4, 5],
      '9:00', 'ativo', 15000) returning id into pl;
  perform private.agendar_plano(pl, now());
  select array_agg((dia at time zone 'America/Sao_Paulo')::date order by dia) into dias
    from public.visitas_plano where plano_id = pl;
  if dias is distinct from array[seg + 10, seg + 17] then
    r := r || 'plano: ' || coalesce(dias::text, 'nada') || ' (segunda ' || seg || '); ';
  end if;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
