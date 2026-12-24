-- #402 (RN-161). Roda depois da migração 20261224000006 e termina com erro de
-- propósito: nada fica gravado. Espera "RESULTADO: tudo certo".
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  pid uuid;
  v text;
  curto text;
begin
  insert into auth.users (id, email) values (u, 'teste-402@exemplo.com');
  select pessoa_id into pid from public.acessos where auth_id = u;
  update public.pessoas set cpf = '52998224725', nascimento = '1990-01-01' where id = pid;
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-402@exemplo.com')::text, true);

  -- App antigo: manda os nomes curtos, até dois da mesma profissão.
  perform public.salvar_cadastro_profissional('cpf', null, '[
    {"profissao":"Limpeza","especialidades":["Passar roupa","Pós-obra"]},
    {"profissao":"Montador"},
    {"profissao":"Diarista","especialidades":["Pós-obra","Limpeza padrão","Limpeza pesada"]}]');
  select string_agg(profissao || array_length(especialidades, 1)::text, ',' order by ordem) into v
    from public.profissoes_do_profissional where profissional_id = pid and especialidades <> '{}';
  if v is distinct from 'Diarista3' then r := r || 'não juntou: ' || coalesce(v, 'nada') || '; '; end if;
  select string_agg(profissao, ',' order by ordem) into v
    from public.profissoes_do_profissional where profissional_id = pid;
  if v is distinct from 'Diarista,Montador de móveis' then r := r || 'cadastro: ' || coalesce(v, 'nada') || '; '; end if;

  -- Salvar o perfil com o nome curto não conta como troca (RN-359).
  for i in 1..5 loop
    perform public.salvar_perfil_profissional(
      p_profissoes => '[{"profissao":"Limpeza"},{"profissao":"Montador"}]');
  end loop;
  if exists (select 1 from private.limites_uso where acao = 'profissoes' and chave = pid::text) then
    r := r || 'contou como troca; ';
  end if;

  -- "Receber chamados de" com o nome curto.
  perform public.receber_chamados_de(array['Montador']);
  select string_agg(profissao, ',') into v from public.profissoes_do_profissional
    where profissional_id = pid and ativa;
  if v is distinct from 'Diarista' then r := r || 'desligou errado: ' || coalesce(v, 'nada') || '; '; end if;

  -- Pedido pelo botão antigo e pelo nome certo: os dois com o mesmo nome.
  foreach curto in array array['Limpeza', 'Diarista'] loop
    insert into public.pedidos (cliente_id, descricao, profissao)
      values (pid, 'teste 402', curto) returning profissao into v;
    if v <> 'Diarista' then r := r || 'pedido: ' || v || '; '; end if;
  end loop;
  perform public.a_distancia_agora('Designer');
  if not exists (select 1 from private.cache_respostas where chave = 'distancia:Designer gráfico') then
    r := r || 'à distância; ';
  end if;

  foreach curto in array array['Limpeza','Jardinagem','Ar-condicionado','Montador','Designer','Professor','Redator'] loop
    if private.nome_do_catalogo(curto) = curto then r := r || 'sem troca: ' || curto || '; '; end if;
  end loop;
  if private.nome_do_catalogo('Encanador') <> 'Encanador' then r := r || 'mexeu no Encanador; '; end if;
  raise exception 'RESULTADO: %', case when r = '' then 'tudo certo' else 'FALHOU ' || r end;
end $$;
