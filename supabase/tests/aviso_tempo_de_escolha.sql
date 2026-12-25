-- Testes da issue #116 (RN-21, RN-304, RN-308, RN-343): avisos do tempo de
-- escolha. Termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid(); v uuid := gen_random_uuid();
  cli uuid; pro uuid; p uuid; caso text; veio text; quer text; s text;
begin
  insert into auth.users (id, email) values (u, 'teste-116c@exemplo.com'), (v, 'pro-116c@exemplo.com');
  select pessoa_id into cli from public.acessos where auth_id = u;
  select pessoa_id into pro from public.acessos where auth_id = v;
  update public.pessoas set nome = 'Ana Teste', genero = 'mulher' where id = cli;
  update public.pessoas set nome = 'Paulo Teste', genero = 'homem' where id = pro;
  insert into public.profissionais (pessoa_id) values (pro);
  insert into public.aparelhos_push (pessoa_id, endpoint, tipo)
    values (cli, 'teste-116c-a', 'fcm'), (pro, 'teste-116c-b', 'fcm');

  foreach caso in array array['cedo', 'um_minuto', 'um_minuto_ja_viu', 'acabou'] loop
    insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
        modo, situacao, latitude, longitude, aceito_em)
      values (cli, pro, 'teste', 'Encanador', 'local', 'aguardando_cliente',
        -23.55, -46.63,
        now() - case caso when 'cedo' then interval '1 minute'
                          when 'acabou' then interval '3 minutes 5 seconds'
                          else interval '2 minutes 10 seconds' end)
      returning id into p;
    if caso = 'um_minuto_ja_viu' then
      update public.pedidos set escolha_vista_em = now() where id = p;
    end if;
    insert into public.chamados (pedido_id, profissional_id, distancia_km, situacao)
      values (p, pro, 2, 'aceito');
    delete from public.avisos_push;

    -- Duas voltas do relógio: o aviso sai uma vez só.
    perform private.vigiar_escolhas();
    perform private.vigiar_escolhas();

    select string_agg(case when pessoa_id = pro then 'pro' else 'cli' end || ': '
        || titulo || ' | ' || corpo || ' | ' || (dados ->> 'tela') || ' '
        || (dados ->> 'modo') || ' ' || ((dados ->> 'pedido') = p::text), '; ')
      into veio from public.avisos_push
      where pessoa_id = cli; -- o do profissional: aviso_nao_escolhido.sql
    quer := case caso
      when 'um_minuto' then 'cli: Falta 1 minuto | Falta 1 minuto para escolher o Paulo. | pedido cliente true'
      when 'acabou' then 'cli: Pedido pausado | O tempo para escolher o Paulo acabou. Toque para buscar de novo. | pedido cliente true'
    end;
    if veio is distinct from quer then
      r := r || caso || ': ' || coalesce(veio, 'nada') || '; ';
    end if;
    select situacao into s from public.pedidos where id = p;
    if s is distinct from (case caso when 'acabou' then 'pausado' else 'aguardando_cliente' end) then
      r := r || caso || ' ficou ' || s || '; ';
    end if;
    update public.pedidos set situacao = 'cancelado', cancelado_por = 'tatu' where id = p;
  end loop;

  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else r end;
end $$;
