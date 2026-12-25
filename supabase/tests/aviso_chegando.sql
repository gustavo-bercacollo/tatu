-- Testes da #116 (RN-165, "está chegando"). Rodar DEPOIS da migração
-- 20261224000009: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; p uuid; caso text; n int; quer int; m int; a record;
begin
  insert into auth.users (id, email) values (u, 'teste-116d@exemplo.com'), (v, 'pro-116d@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Paulo Teste', genero = 'homem' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-116d-a', 'fcm'), (pro, 'teste-116d-b', 'fcm');
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v, 'role', 'authenticated')::text, true);

  foreach caso in array array['rota_longe', 'rota_perto', 'rota_no_limite',
      'reta_longe', 'reta_perto', 'ainda_nao_saiu', 'chegou'] loop
    insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
        modo, situacao, latitude, longitude, saiu_em)
      values (cli, pro, 'teste', 'Encanador', 'local',
        case caso when 'ainda_nao_saiu' then 'valor_confirmado'
                  when 'chegou' then 'chegou' else 'a_caminho' end,
        -23.55, -46.63, now())
      returning id into p;
    delete from public.avisos_push;
    -- 0,02 grau de latitude = ~2,2 km (mais de 5 min); 0,002 = ~220 m.
    -- Duas posições seguidas: o aviso sai uma vez só.
    for i in 1..2 loop
      if caso like 'reta%' then
        -- Como o app antigo chama: sem os segundos.
        m := public.enviar_posicao_atendimento(p,
          -23.55 + case caso when 'reta_perto' then 0.002 else 0.02 end, -46.63);
      else
        m := public.enviar_posicao_atendimento(p, -23.55 + 0.002, -46.63,
          case caso when 'rota_longe' then 300 when 'rota_no_limite' then 120 else 90 end);
      end if;
    end loop;
    select count(*) into n from public.avisos_push;
    quer := case when caso in ('rota_perto', 'reta_perto') then 1 else 0 end;
    if n <> quer then r := r || caso || ': ' || n || ' avisos; '; end if;
    if (m is null) <> (caso = 'chegou') then r := r || caso || ': metros ' || coalesce(m::text, 'nulo') || '; '; end if;
    if quer = 1 then
      select * into a from public.avisos_push;
      if a.pessoa_id <> cli or a.titulo <> 'O Paulo está chegando'
         or a.corpo <> 'Menos de 2 minutos. Deixe o código à mão.'
         or a.dados <> jsonb_build_object('tela', 'pedido', 'pedido', p, 'modo', 'cliente') then
        r := r || caso || ': ' || a.titulo || ' | ' || a.corpo || ' | ' || a.dados || '; ';
      end if;
    end if;
    update public.pedidos set situacao = 'cancelado', cancelado_por = 'tatu' where id = p;
  end loop;

  if has_function_privilege('anon',
      'public.enviar_posicao_atendimento(uuid, double precision, double precision, integer)', 'execute') then
    r := r || 'aberta a quem não tem conta; ';
  end if;
  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
