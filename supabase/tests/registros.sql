-- Testes da issue #181. Rodar no SQL Editor DEPOIS da migração
-- 20261216000011: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u uuid := gen_random_uuid();
  pid uuid;
  fid uuid;
  fila jsonb;
begin
  insert into auth.users (id, email) values (u, 'teste-181@exemplo.com');
  select pessoa_id into pid from public.acessos where auth_id = u;
  insert into public.profissionais (pessoa_id) values (pid);
  insert into public.profissoes_do_profissional
    (profissional_id, profissao, registro_conselho, registro_uf, registro_numero)
    values (pid, 'Advogado', 'OAB', 'SP', '123456') returning id into fid;
  if (select registro_desde from public.profissoes_do_profissional where id = fid) is null then
    r := r || 'sem data de entrada; ';
  end if;

  -- Conta comum não vê a fila nem decide.
  perform set_config('request.jwt.claims',
    json_build_object('sub', u, 'email', 'teste-181@exemplo.com')::text, true);
  begin
    perform public.painel_fila_registros('esperando');
    r := r || 'conta comum viu a fila; ';
  exception when others then null;
  end;
  begin
    perform public.painel_decidir_registro(fid, 'liberar', null);
    r := r || 'conta comum liberou; ';
  exception when others then null;
  end;

  -- Time: o registro está na fila; "não encontrado" exige motivo.
  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  fila := public.painel_fila_registros('esperando');
  if not exists (select 1 from jsonb_array_elements(fila) e where (e ->> 'id')::uuid = fid) then
    r := r || 'fora da fila; ';
  end if;
  begin
    perform public.painel_decidir_registro(fid, 'nao_encontrado', ' ');
    r := r || 'recusou sem motivo; ';
  exception when others then null;
  end;
  perform public.painel_decidir_registro(fid, 'nao_encontrado', 'Número não existe na OAB-SP');
  if (select situacao from public.profissoes_do_profissional where id = fid) <> 'nao_encontrada' then
    r := r || 'não marcou não encontrado; ';
  end if;

  -- Profissional corrige o número: volta para a fila, sem o motivo antigo.
  update public.profissoes_do_profissional set registro_numero = '654321' where id = fid;
  if (select situacao from public.profissoes_do_profissional where id = fid) <> 'em_analise'
     or (select registro_motivo from public.profissoes_do_profissional where id = fid) is not null then
    r := r || 'correção não voltou para a fila; ';
  end if;

  -- Liberar: fica registrado quem e quando.
  perform public.painel_decidir_registro(fid, 'liberar', null);
  if (select situacao from public.profissoes_do_profissional where id = fid) <> 'liberada'
     or (select registro_decidido_por from public.profissoes_do_profissional where id = fid)
        <> 'gustavo@apptatu.com.br' then
    r := r || 'liberar; ';
  end if;
  if not exists (select 1 from jsonb_array_elements(public.painel_fila_registros('decididos')) e
                  where (e ->> 'id')::uuid = fid) then
    r := r || 'fora dos decididos; ';
  end if;

  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
