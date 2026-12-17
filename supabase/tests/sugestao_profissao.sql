-- Testes da issue #233. Rodar no SQL Editor DEPOIS da migração
-- 20261217000003: termina com erro de propósito, então nada fica gravado.
do $$
declare
  r text := '';
  u1 uuid := gen_random_uuid();
  u2 uuid := gen_random_uuid();
  p1 uuid;
  sid uuid;
begin
  insert into auth.users (id, email) values (u1, 'teste-233a@exemplo.com'), (u2, 'teste-233b@exemplo.com');
  select pessoa_id into p1 from public.acessos where auth_id = u1;
  perform set_config('request.jwt.claims', json_build_object('sub', u1)::text, true);
  perform public.sugerir_profissao('  Afinador   de piano ');
  perform public.sugerir_profissao('afinador de piano'); -- repetida: ignora
  if jsonb_array_length(public.minhas_sugestoes_profissao()) <> 1 then r := r || 'repetiu; '; end if;
  begin
    perform public.sugerir_profissao('ab');
    r := r || 'aceitou nome curto; ';
  exception when others then null;
  end;
  begin
    perform public.painel_fila_sugestoes_profissao('esperando');
    r := r || 'conta comum viu a fila; ';
  exception when others then null;
  end;
  perform public.sugerir_profissao('Domador'); perform public.sugerir_profissao('Ourives');
  begin
    perform public.sugerir_profissao('Quarta');
    r := r || 'passou de 3 no dia; ';
  exception when others then null;
  end;
  perform set_config('request.jwt.claims', json_build_object('sub', u2)::text, true);
  perform public.sugerir_profissao('Afinador de piano');
  -- Time: vê as duas iguais juntas e recusar exige motivo.
  perform set_config('request.jwt.claims',
    json_build_object('sub', gen_random_uuid(), 'email', 'gustavo@apptatu.com.br')::text, true);
  select (e ->> 'id')::uuid into sid
    from jsonb_array_elements(public.painel_fila_sugestoes_profissao('esperando')) e
   where e ->> 'nome' = 'Afinador de piano' and (e ->> 'pedidos')::int = 2 limit 1;
  if sid is null then r := r || 'não juntou as iguais; '; end if;
  begin
    perform public.painel_decidir_sugestao_profissao(sid, 'recusada', ' ');
    r := r || 'recusou sem motivo; ';
  exception when others then null;
  end;
  perform public.painel_decidir_sugestao_profissao(sid, 'aprovada');
  if exists (select 1 from public.sugestoes_profissao
              where lower(nome) = 'afinador de piano' and situacao <> 'aprovada') then
    r := r || 'não aprovou as iguais; ';
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u1)::text, true);
  if not exists (select 1 from jsonb_array_elements(public.minhas_sugestoes_profissao()) e
                  where e ->> 'situacao' = 'aprovada') then r := r || 'app não vê aprovada; '; end if;
  raise exception '%', case when r = '' then 'OK' else 'FALHOU: ' || r end;
end $$;
