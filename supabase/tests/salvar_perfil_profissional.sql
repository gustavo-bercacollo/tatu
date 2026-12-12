-- Testes da issue #170. Rodar no SQL Editor DEPOIS da migração
-- 20261212000001: termina com erro de propósito, então nada fica gravado.
-- A mensagem do erro é o resultado ("OK" ou "FALHOU: ...").
do $$
declare
  eu uuid;
  login_id uuid;
  r text := '';
  j jsonb;
begin
  select a.pessoa_id, a.auth_id into eu, login_id
    from public.acessos a
    join public.profissionais f on f.pessoa_id = a.pessoa_id
    where f.verificacao = 'aprovada' limit 1;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', login_id, 'role', 'authenticated')::text, true);
  delete from private.limites_uso where acao = 'cadastro' and chave = eu::text;

  perform public.salvar_perfil_profissional(p_profissoes =>
    '[{"profissao":"Encanador","especialidades":["Reparos"],"modo":"local",
       "registro_conselho":"X","registro_uf":"SP","registro_numero":"123"},
      {"profissao":"Pintor","especialidades":[],"modo":"local"}]');
  update public.profissoes_do_profissional set situacao = 'liberada'
    where profissional_id = eu and profissao = 'Encanador';
  perform public.receber_chamados_de(array['Pintor']);

  -- Cada campo muda sozinho.
  perform public.salvar_perfil_profissional(p_sobre => ' Oi ');
  perform public.salvar_perfil_profissional(p_raio_km => 7);
  perform public.salvar_perfil_profissional('email', 'teste@teste.invalid');
  -- Trocar especialidade e trazer uma nova não mexe no registro nem em ativa.
  perform public.salvar_perfil_profissional(p_profissoes =>
    '[{"profissao":"Encanador","especialidades":["Esgoto"],"modo":"local",
       "registro_conselho":"X","registro_uf":"SP","registro_numero":"123"},
      {"profissao":"Pintor","especialidades":[],"modo":"local"},
      {"profissao":"Diarista","especialidades":[],"modo":"local"}]');
  j := public.meu_cadastro_profissional();
  if j->>'sobre' <> 'Oi' then r := r || 'sobre; '; end if;
  if (j->>'raio_km')::int <> 7 then r := r || 'raio; '; end if;
  if j->>'pix_tipo' <> 'email' or j->>'chave_pix' <> 'teste@teste.invalid' then
    r := r || 'pix; '; end if;
  if jsonb_array_length(j->'profissoes') <> 3 then r := r || 'quantas; '; end if;
  if j->'profissoes'->0->>'situacao' <> 'liberada' then r := r || 'registro; '; end if;
  if j->'profissoes'->0->'especialidades' <> '["Esgoto"]' then r := r || 'especialidade; '; end if;
  if (j->'profissoes'->1->>'ativa')::boolean then r := r || 'ativa; '; end if;
  if j->>'verificacao' <> 'aprovada' then r := r || 'verificacao; '; end if;

  -- Sai a única ligada: as outras ligam (RN-11).
  perform public.salvar_perfil_profissional(p_profissoes =>
    '[{"profissao":"Pintor","especialidades":[],"modo":"local"}]');
  if not (public.meu_cadastro_profissional()->'profissoes'->0->>'ativa')::boolean then
    r := r || 'ultima ligada; '; end if;

  begin
    perform public.receber_chamados_de(array['Pintor']);
    r := r || 'desligou a última; ';
  exception when raise_exception then null; end;
  begin
    perform public.salvar_perfil_profissional(p_raio_km => 50);
    r := r || 'raio fora; ';
  exception when raise_exception then null; end;
  begin
    for i in 1..25 loop
      perform public.salvar_perfil_profissional(p_raio_km => 7);
    end loop;
    r := r || 'limite; ';
  exception when sqlstate 'PT429' then null; end;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
