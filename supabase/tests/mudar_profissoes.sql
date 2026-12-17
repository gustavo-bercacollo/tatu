-- Testes da issue #229. Rodar no SQL Editor DEPOIS da migração
-- 20261217000001: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  pid uuid;
begin
  insert into auth.users (id, email) values (u, 'teste-229@exemplo.com');
  select pessoa_id into pid from public.acessos where auth_id = u;
  update public.pessoas set cpf = '52998224725', nascimento = '1990-01-01' where id = pid;
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-229@exemplo.com')::text, true);
  -- Cadastro com 2 profissões: não conta.
  perform public.salvar_cadastro_profissional('cpf', null,
    '[{"profissao":"Encanador"},{"profissao":"Pintor"}]');
  -- 1: tira o Pintor. 2 e 3: troca Encanador por Eletricista (tira + põe).
  perform public.salvar_perfil_profissional(p_profissoes => '[{"profissao":"Encanador"}]');
  perform public.salvar_perfil_profissional(p_profissoes => '[{"profissao":"Eletricista"}]');
  if (select array_agg(profissao) from public.profissoes_do_profissional
       where profissional_id = pid) <> array['Eletricista'] then
    r := r || 'troca não gravou; ';
  end if;
  -- 4ª mudança no mês: barrada, nada muda.
  begin
    perform public.salvar_perfil_profissional(
      p_profissoes => '[{"profissao":"Eletricista"},{"profissao":"Pintor"}]');
    r := r || 'passou do limite; ';
  exception when others then
    if sqlerrm <> 'muitas_mudancas_profissoes' then r := r || 'erro errado: ' || sqlerrm || '; '; end if;
  end;
  -- Só mexer nas especialidades não conta.
  begin
    perform public.salvar_perfil_profissional(
      p_profissoes => '[{"profissao":"Eletricista","especialidades":["Tomadas"]}]');
  exception when others then r := r || 'especialidade contou: ' || sqlerrm || '; ';
  end;
  -- O caminho do cadastro também respeita o limite.
  begin
    perform public.salvar_cadastro_profissional('cpf', null, '[{"profissao":"Pintor"}]');
    r := r || 'cadastro furou o limite; ';
  exception when others then null;
  end;
  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
