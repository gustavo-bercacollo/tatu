-- Testes da issue #116. Rodar no SQL Editor DEPOIS da migração
-- 20261224000008: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; conv uuid; p uuid; caso text; veio text; quer text;
  eu_cli text := jsonb_build_object('sub', u, 'role', 'authenticated')::text;
  eu_pro text := jsonb_build_object('sub', v, 'role', 'authenticated')::text;
begin
  insert into auth.users (id, email) values (u, 'teste-116@exemplo.com'), (v, 'pro-116@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Paulo Teste', genero = 'homem' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-116-a', 'fcm'), (pro, 'teste-116-b', 'fcm');
  insert into public.conversas (cliente_id, profissional_id) values (cli, pro) returning id into conv;

  -- "sair" fica por último: ele bloqueia os dois.
  foreach caso in array array['negociando', 'a_caminho_gratis', 'a_caminho_custo',
                              'profissional', 'nao_apareceu', 'tatu', 'sair'] loop
    insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
        modo, situacao, latitude, longitude, saiu_em)
      values (cli, pro, 'teste', 'Encanador', 'local',
        case when caso = 'negociando' then 'negociando'
             when caso = 'nao_apareceu' then 'chegou' else 'a_caminho' end,
        -23.55, -46.63,
        now() - case when caso = 'a_caminho_custo' then interval '10 minutes'
                     else interval '1 minute' end)
      returning id into p;
    insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada,
        visita_centavos, servico_centavos, situacao, vale_ate)
      values (p, conv, pro, 'valor', 1, 4000, 5000, 'confirmada', now());
    insert into public.chamados (pedido_id, profissional_id, distancia_km, situacao)
      values (p, pro, 2, 'aceito');
    delete from public.avisos_push;

    if caso = 'profissional' then
      perform set_config('request.jwt.claims', eu_pro, true);
      perform public.cancelar_atendimento_profissional(p);
    elsif caso = 'sair' then
      perform set_config('request.jwt.claims', eu_cli, true);
      perform public.sair_do_atendimento('cliente', p);
    elsif caso = 'tatu' then
      update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
        cancelado_por = 'tatu' where id = p;
    elsif caso = 'nao_apareceu' then
      update public.pedidos set situacao = 'cancelado', cancelado_em = now(),
        cancelado_por = 'profissional', encerramento = 'nao_apareceu',
        deslocamento_centavos = 700 where id = p;
    else
      perform set_config('request.jwt.claims', eu_cli, true);
      perform public.cancelar_atendimento(p, 'outro');
    end if;

    select string_agg(case when pessoa_id = pro then 'pro' else 'cli' end || ': '
        || titulo || ' | ' || corpo || ' | ' || (dados ->> 'tela') || ' '
        || (dados ->> 'modo'), '; ')
      into veio from public.avisos_push;
    quer := case caso
      when 'negociando' then 'pro: A Ana cancelou | Não conta contra você. | encerrado profissional'
      when 'a_caminho_gratis' then 'pro: A Ana cancelou | Pode parar o deslocamento. Não conta contra você. | encerrado profissional'
      when 'a_caminho_custo' then 'pro: A Ana cancelou | Pode parar o deslocamento. Você recebe R$ 7 de deslocamento. | encerrado profissional'
      when 'profissional' then 'cli: O Paulo teve um imprevisto | O atendimento foi cancelado. Nada foi cobrado. | encerrado cliente'
      when 'nao_apareceu' then 'cli: Você não estava no local | Você paga só o deslocamento: R$ 7. | encerrado cliente'
    end;
    if veio is distinct from quer then
      r := r || caso || ': ' || coalesce(veio, 'nada') || '; ';
    end if;
  end loop;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
