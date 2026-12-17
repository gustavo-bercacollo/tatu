-- Testes da issue #231. Rodar no SQL Editor DEPOIS da migração
-- 20261217000002: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  pid uuid;
  sid uuid;
  pr text;
begin
  insert into auth.users (id, email) values (u, 'teste-231@exemplo.com');
  select pessoa_id into pid from public.acessos where auth_id = u;
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-231@exemplo.com')::text, true);
  perform public.enviar_sugestao('cliente', 'ideia', 'Filtro por avaliação',
    pid::text || '/a.jpg', '1.0.0', 'android');
  select id into sid from public.sugestoes where pessoa_id = pid;
  -- Print na pasta de outra pessoa: recusa.
  begin
    perform public.enviar_sugestao('cliente', 'ideia', 'x', gen_random_uuid()::text || '/b.jpg', '1', 'a');
    r := r || 'aceitou print de outra pasta; ';
  exception when others then null;
  end;
  -- Conta comum não vê a fila.
  begin
    perform public.painel_fila_sugestoes('novas');
    r := r || 'conta comum viu a fila; ';
  exception when others then null;
  end;
  -- Limite: 5 por dia (já foi 1).
  for i in 1..4 loop
    perform public.enviar_sugestao('cliente', 'outro', 'teste ' || i, null, '1', 'a');
  end loop;
  begin
    perform public.enviar_sugestao('cliente', 'outro', 'sexta', null, '1', 'a');
    r := r || 'passou de 5 no dia; ';
  exception when others then
    if sqlerrm <> 'muitas_sugestoes' then r := r || 'erro: ' || sqlerrm || '; '; end if;
  end;
  -- Time: vê, guarda, arquiva (devolve o print e tira da linha), apaga.
  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  if not exists (select 1 from jsonb_array_elements(public.painel_fila_sugestoes('novas')) e
                  where (e ->> 'id')::uuid = sid) then r := r || 'fora das novas; '; end if;
  perform public.painel_mudar_sugestao(sid, 'lida');
  perform public.painel_mudar_sugestao(sid, 'guardada');
  if not exists (select 1 from jsonb_array_elements(public.painel_fila_sugestoes('guardadas')) e
                  where (e ->> 'id')::uuid = sid) then r := r || 'não guardou; '; end if;
  pr := public.painel_mudar_sugestao(sid, 'arquivada');
  if pr is distinct from pid::text || '/a.jpg'
     or (select print from public.sugestoes where id = sid) is not null then
    r := r || 'arquivar não tirou o print; ';
  end if;
  perform public.painel_apagar_sugestao(sid);
  if exists (select 1 from public.sugestoes where id = sid) then r := r || 'não apagou; '; end if;
  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
