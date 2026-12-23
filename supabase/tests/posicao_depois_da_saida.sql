-- Teste da migração 20261222000007. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  cli uuid; pro uuid; u uuid := gen_random_uuid(); d uuid;
begin
  insert into auth.users (id, email) values (u, 'c@teste.invalid');
  insert into public.pessoas (nome, genero, nascimento) values ('Ana', 'mulher', '1990-01-01') returning id into cli;
  insert into public.pessoas (nome, genero, nascimento) values ('Luiza', 'mulher', '1990-01-01') returning id into pro;
  insert into public.acessos (auth_id, pessoa_id) values (u, cli) on conflict (auth_id) do update set pessoa_id = excluded.pessoa_id;
  insert into public.profissionais (pessoa_id, verificacao, posicao, posicao_em)
    values (pro, 'aprovada', 'POINT(-43.2 -22.9)', now() - interval '30 seconds');
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao, situacao, saiu_em, latitude, longitude)
    values (cli, pro, 'Tomada', 'Eletricista', 'a_caminho', now() - interval '10 seconds', -22.95, -43.2) returning id into d;
  perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
  if public.onde_esta_profissional(d) is not null then
    raise exception 'FALHOU: serviço usa a posição de antes da saída'; end if;
  update public.profissionais set posicao_em = now() - interval '5 seconds' where pessoa_id = pro;
  if public.onde_esta_profissional(d)->>'minutos' is null then
    raise exception 'FALHOU: serviço sem o tempo depois da saída'; end if;

  -- No retorno vale a saída do retorno, não a do serviço.
  update public.pedidos set situacao = 'concluido', concluido_em = now(), saiu_em = now() - interval '1 day' where id = d;
  insert into public.retornos (pedido_id, cliente_id, profissional_id, motivo, situacao, saiu_em, retido, valor_centavos)
    values (d, cli, pro, 'Ficou mal feito', 'a_caminho', now(), true, 15000);
  if public.onde_esta_profissional(d) is not null then
    raise exception 'FALHOU: retorno usa a posição de antes da saída'; end if;
  update public.profissionais set posicao_em = now() where pessoa_id = pro;
  if public.onde_esta_profissional(d)->>'minutos' is null then
    raise exception 'FALHOU: retorno sem o tempo depois da saída'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
