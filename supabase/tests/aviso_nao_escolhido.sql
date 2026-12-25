-- Testes da #116 (RN-305). Rodar DEPOIS da migração 20261224000010: termina
-- com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; p uuid; caso text; veio text; quer text;
  eu_cli text := jsonb_build_object('sub', u, 'role', 'authenticated')::text;
  eu_pro text := jsonb_build_object('sub', v, 'role', 'authenticated')::text;
begin
  insert into auth.users (id, email) values (u, 'teste-116e@exemplo.com'), (v, 'pro-116e@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Paulo Teste', genero = 'homem' where id = pro;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-116e-a', 'fcm'), (pro, 'teste-116e-b', 'fcm');

  foreach caso in array array['outro', 'outro_online', 'tempo', 'tempo_pelo_app_dele',
                              'cancelou', 'desistiu', 'escolheu'] loop
    update public.profissionais set online = (caso = 'outro_online') where pessoa_id = pro;
    insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
        modo, situacao, latitude, longitude, aceito_em)
      values (cli, pro, 'teste', 'Encanador', 'local', 'aguardando_cliente',
        -23.55, -46.63,
        now() - case when caso like 'tempo%' then interval '4 minutes' else interval '1 minute' end)
      returning id into p;
    insert into public.chamados (pedido_id, profissional_id, distancia_km, situacao)
      values (p, pro, 2, 'aceito');
    delete from public.avisos_push;

    perform set_config('request.jwt.claims',
      case when caso in ('tempo_pelo_app_dele', 'desistiu') then eu_pro
           when caso = 'tempo' then '' else eu_cli end, true);
    if caso like 'outro%' then perform public.ver_outro(p);
    elsif caso = 'tempo' then perform private.vigiar_escolhas();
    elsif caso = 'tempo_pelo_app_dele' then perform public.meu_aceite(p);
    elsif caso = 'cancelou' then perform public.cancelar_pedido(p);
    elsif caso = 'desistiu' then perform public.desistir_chamado(p);
    else update public.pedidos set situacao = 'negociando' where id = p;
    end if;

    -- O cliente tem os avisos dele (RN-308); aqui só os do profissional.
    select string_agg(titulo || ' | ' || corpo || ' | ' || (dados ->> 'tela')
        || ' ' || (dados ->> 'modo'), '; ')
      into veio from public.avisos_push where pessoa_id = pro;
    quer := case caso
      when 'outro' then 'A Ana escolheu outro profissional | Não conta contra você. | inicio profissional'
      when 'outro_online' then 'A Ana escolheu outro profissional | Não conta contra você. Você continua recebendo chamados. | inicio profissional'
      when 'tempo' then 'A Ana não escolheu a tempo | Não conta contra você. | inicio profissional'
      when 'tempo_pelo_app_dele' then 'A Ana não escolheu a tempo | Não conta contra você. | inicio profissional'
      when 'cancelou' then 'A Ana cancelou o pedido | Não conta contra você. | inicio profissional'
      when 'escolheu' then 'Ana escolheu você | Combinem os detalhes e o valor por aqui. | chat profissional'
    end;
    if veio is distinct from quer then
      r := r || caso || ': ' || coalesce(veio, 'nada') || '; ';
    end if;
    update public.pedidos set situacao = 'cancelado', cancelado_por = 'tatu',
      profissional_id = null where id = p and situacao <> 'cancelado';
  end loop;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
