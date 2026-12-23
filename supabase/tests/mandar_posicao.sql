-- Teste da migração 20261223000001. Rodar DEPOIS dela: termina com erro de
-- propósito ("RESULTADO: tudo certo"), então nada fica gravado.
do $teste$
declare
  pro uuid; up uuid := gen_random_uuid(); f public.profissionais; antes timestamptz;
begin
  insert into auth.users (id, email) values (up, 'p@teste.invalid');
  insert into public.pessoas (nome, genero, nascimento) values ('Luiza', 'mulher', '1990-01-01') returning id into pro;
  insert into public.acessos (auth_id, pessoa_id) values (up, pro)
    on conflict (auth_id) do update set pessoa_id = excluded.pessoa_id;
  insert into public.profissionais (pessoa_id, verificacao) values (pro, 'aprovada');
  perform set_config('request.jwt.claims', json_build_object('sub', up, 'role', 'authenticated')::text, true);

  -- Online: a posição entra.
  perform public.ficar_online(true, -23.5, -46.6);
  update public.profissionais set posicao_em = now() - interval '1 hour' where pessoa_id = pro;
  if not public.mandar_posicao(-23.6, -46.7) then raise exception 'FALHOU: online não aceitou'; end if;
  select * into f from public.profissionais where pessoa_id = pro;
  if not f.online or f.posicao_em < now() - interval '1 minute'
     or round(extensions.st_y(f.posicao::extensions.geometry)::numeric, 1) <> -23.6 then
    raise exception 'FALHOU: posição não mudou'; end if;

  -- Ficou offline: a posição atrasada não religa nem muda nada.
  perform public.ficar_online(false);
  antes := f.posicao_em;
  if public.mandar_posicao(-22.0, -45.0) then raise exception 'FALHOU: aceitou offline'; end if;
  select * into f from public.profissionais where pessoa_id = pro;
  if f.online then raise exception 'FALHOU: religou sozinho'; end if;
  if f.posicao_em <> antes or round(extensions.st_y(f.posicao::extensions.geometry)::numeric, 1) <> -23.6 then
    raise exception 'FALHOU: mudou a posição de quem está offline'; end if;

  begin
    perform public.mandar_posicao(100, 0);
    raise exception 'FALHOU: aceitou posição impossível';
  exception when others then
    if sqlerrm <> 'sem_localizacao' then raise; end if;
  end;
  if has_function_privilege('anon', 'public.mandar_posicao(double precision, double precision)', 'execute') then
    raise exception 'FALHOU: aberta a quem não tem conta'; end if;
  raise exception 'RESULTADO: tudo certo';
end $teste$;
