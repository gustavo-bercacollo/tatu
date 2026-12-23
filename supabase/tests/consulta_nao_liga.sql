-- Teste da migração 20261223000002. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  pro uuid; up uuid := gen_random_uuid(); ligado boolean;
begin
  insert into auth.users (id, email) values (up, 'p@teste.invalid');
  insert into public.pessoas (nome, genero, nascimento) values ('Luiza', 'mulher', '1990-01-01') returning id into pro;
  insert into public.acessos (auth_id, pessoa_id) values (up, pro)
    on conflict (auth_id) do update set pessoa_id = excluded.pessoa_id;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  perform set_config('request.jwt.claims', json_build_object('sub', up, 'role', 'authenticated')::text, true);

  -- Online: consultar não tira do ar.
  perform public.ficar_online(true, -23.5, -46.6);
  if jsonb_typeof(public.meus_chamados()) <> 'array' then raise exception 'FALHOU: resposta'; end if;
  select online into ligado from public.profissionais where pessoa_id = pro;
  if not ligado then raise exception 'FALHOU: consulta tirou do ar'; end if;

  -- Acabou de ficar offline (posição de agora): consultar não religa.
  perform public.ficar_online(false);
  perform public.meus_chamados();
  select online into ligado from public.profissionais where pessoa_id = pro;
  if ligado then raise exception 'FALHOU: a consulta religou'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
