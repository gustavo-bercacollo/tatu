-- #296 (RN-40, RN-184, RN-262): as fotos do retorno eram sempre recusadas.
-- O app manda cada foto como {"caminho", "em"} e o servidor só aceitava o
-- caminho solto. Agora aceita os dois (o APK já instalado volta a
-- funcionar); a hora continua sendo a do servidor, nunca a do celular.
create or replace function private.fotos_certas(p_pedido uuid, p jsonb, p_max int)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  f jsonb;
  c text;
  r jsonb := '[]'::jsonb;
  quando timestamptz;
begin
  if jsonb_typeof(coalesce(p, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p, '[]'::jsonb)) > p_max then
    raise exception 'fotos_invalidas';
  end if;
  for f in select * from jsonb_array_elements(coalesce(p, '[]'::jsonb)) loop
    c := case when jsonb_typeof(f) = 'object' then f->>'caminho' else f #>> '{}' end;
    select o.created_at into quando from storage.objects o
      where o.bucket_id = 'retornos' and o.name = c
        and o.owner_id = (select auth.uid())::text
        and split_part(c, '/', 1) = p_pedido::text;
    if not found then
      raise exception 'fotos_invalidas';
    end if;
    r := r || jsonb_build_object('caminho', c, 'em', quando);
  end loop;
  return r;
end $$;
