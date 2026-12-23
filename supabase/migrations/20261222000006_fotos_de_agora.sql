-- 22/12/2026 (#311, RN-265, regras v100): cada um recebe e abre só as
-- próprias fotos de agora; o time do Tatu continua vendo todas. As outras
-- fotos (problema, explicação e serviço pronto) seguem para os dois.
-- Tentar de novo depois de a internet cair não grava a mesma foto duas
-- vezes. Pode ser aplicada antes ou depois do app.
begin;

do $$
declare
  def text;
  antigo text;
  novo text;
begin
  -- 1. O que cada um recebe em `ver_retornos` e `agir_no_retorno`.
  def := pg_get_functiondef('private.retorno_json(public.retornos, uuid)'::regprocedure);
  antigo := '''fotos_agora'', r.fotos_agora,';
  novo := '''fotos_agora'', coalesce((select jsonb_agg(f order by n)
      from jsonb_array_elements(r.fotos_agora) with ordinality as x(f, n)
      where (f->>''do_cliente'')::boolean = (r.cliente_id = eu)), ''[]''::jsonb),';
  if (length(def) - length(replace(def, antigo, ''))) / length(antigo) <> 1 then
    raise exception 'retorno_json: trecho não encontrado uma vez só';
  end if;
  execute replace(def, antigo, novo);

  -- 2. A mesma foto de novo: já está lá, só devolve o retorno.
  def := pg_get_functiondef('public.agir_no_retorno(uuid, text, int, jsonb)'::regprocedure);
  antigo := 'elsif p_acao = ''foto_agora'' and st = ''tatu_decide'' then';
  novo := 'elsif p_acao = ''foto_agora'' and exists (
      select 1 from jsonb_array_elements(r.fotos_agora) f
      where (f->>''do_cliente'')::boolean = cliente
        and f->>''caminho'' = coalesce(p_dados->''fotos''->0->>''caminho'',
                                       p_dados->''fotos''->>0)) then
    return private.retorno_json(r, eu);

  ' || antigo;
  if (length(def) - length(replace(def, antigo, ''))) / length(antigo) <> 1 then
    raise exception 'agir_no_retorno: trecho não encontrado uma vez só';
  end if;
  execute replace(def, antigo, novo);
end $$;

-- 3. O arquivo: quem mandou abre; o outro só abre o que já foi registrado
-- como foto dos dois (o arquivo chega à pasta um instante antes de ser
-- registrado, e nesse meio-tempo é só de quem mandou). Vale também para a
-- lista da pasta: o caminho da foto do outro não aparece.
create function private.vejo_foto_do_retorno(nome text, dono text)
returns boolean
language sql stable security definer set search_path = '' as $$
  with eu as (select private.papel_no_pedido(private.pasta(nome)) as papel)
  select eu.papel is not null and (
    dono = (select auth.uid())::text
    or exists (
      select 1 from public.retornos r,
        lateral jsonb_array_elements(r.fotos || r.fotos_explicacao
          || jsonb_build_array(r.foto_pronto)
          || coalesce((select jsonb_agg(a) from jsonb_array_elements(r.fotos_agora) a
                where (a->>'do_cliente')::boolean = (eu.papel = 'cliente')),
              '[]'::jsonb)) f
      where r.pedido_id = private.pasta(nome) and f->>'caminho' = nome))
  from eu
$$;
revoke execute on function private.vejo_foto_do_retorno(text, text) from public, anon;
grant execute on function private.vejo_foto_do_retorno(text, text) to authenticated;

drop policy retornos_ver on storage.objects;
create policy retornos_ver on storage.objects for select to authenticated
  using (bucket_id = 'retornos'
         and private.vejo_foto_do_retorno(name, owner_id));

commit;
notify pgrst, 'reload schema';
