-- #360 (RN-373): o código do e-mail novo só sai depois que o do atual foi
-- confirmado. O Supabase cria os dois códigos de uma vez; o gancho
-- `enviar-email` manda o do atual e guarda aqui o do novo, até a vez dele.
-- Guardado em `private`, que o app não alcança, e por no máximo um dia.

create table private.trocas_email (
  auth_id uuid primary key, -- sem chave estrangeira: o gancho grava enquanto
                            -- o Supabase ainda segura a linha de auth.users
  novo text not null,
  codigo text not null,
  criado_em timestamptz not null default now()
);
alter table private.trocas_email enable row level security;

create function public.guardar_codigo_troca(p_auth uuid, p_novo text, p_codigo text)
returns void
language sql security definer set search_path = '' as $$
  insert into private.trocas_email (auth_id, novo, codigo)
  values (p_auth, p_novo, p_codigo)
  on conflict (auth_id) do update
    set novo = excluded.novo, codigo = excluded.codigo, criado_em = now();
$$;

-- O que mandar para o e-mail novo. Vazio enquanto o atual não confirmou.
create function public.codigo_da_troca(p_auth uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('para', t.novo, 'codigo', t.codigo)
    from private.trocas_email t
    join auth.users u on u.id = t.auth_id
   where t.auth_id = p_auth
     and u.email_change_confirm_status = 1
     and lower(u.email_change) = lower(t.novo)
$$;

revoke execute on function public.guardar_codigo_troca(uuid, text, text),
  public.codigo_da_troca(uuid) from public, anon, authenticated;
grant execute on function public.guardar_codigo_troca(uuid, text, text),
  public.codigo_da_troca(uuid) to service_role;

create function private.mandar_codigo_da_troca(p_auth uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/enviar-email',
    body := jsonb_build_object('troca', p_auth),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
end $$;
revoke execute on function private.mandar_codigo_da_troca(uuid) from public;

-- O atual confirmou: manda o do novo, que passa a valer 10 minutos a partir
-- de agora (RN-02). O e-mail mudou: o código guardado some.
create function private.passo_da_troca() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.email is distinct from old.email then
    delete from private.trocas_email where auth_id = new.id;
  elsif new.email_change_confirm_status = 1
        and old.email_change_confirm_status is distinct from 1
        and exists (select 1 from private.trocas_email t
                    where t.auth_id = new.id
                      and lower(t.novo) = lower(new.email_change)) then
    new.email_change_sent_at := now();
    begin
      if (public.contar_codigo_email(new.email_change)->>'ok')::boolean then
        perform private.mandar_codigo_da_troca(new.id);
      end if;
    exception when others then
      -- Não trava a conferência: a pessoa ainda pode tocar em "Reenviar".
      raise warning 'troca_email: %', sqlerrm;
    end;
  end if;
  return new;
end $$;
revoke execute on function private.passo_da_troca() from public;

create trigger passo_da_troca
  before update of email, email_change_confirm_status on auth.users
  for each row execute function private.passo_da_troca();

-- "Reenviar" no 2º passo: manda de novo só o do e-mail novo.
create function public.reenviar_codigo_da_troca() returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := auth.uid();
  para text;
begin
  select t.novo into para
    from private.trocas_email t join auth.users u on u.id = t.auth_id
   where t.auth_id = eu
     and u.email_change_confirm_status = 1
     and lower(u.email_change) = lower(t.novo)
     and t.criado_em > now() - interval '1 hour';
  if para is null then
    raise exception 'troca_vencida';
  end if;
  -- RN-345: os mesmos limites de qualquer código por e-mail.
  perform private.checar_limite('codigo_email', lower(btrim(para)),
    private.config('limite_codigos_15min', 3), 900, 'muitos_codigos');
  perform private.checar_limite('codigo_email', lower(btrim(para)),
    private.config('limite_codigos_dia', 10), 0, 'muitos_codigos');
  perform private.contar_uso('codigo_email', lower(btrim(para)));
  update auth.users set email_change_sent_at = now() where id = eu;
  perform private.mandar_codigo_da_troca(eu);
end $$;
revoke execute on function public.reenviar_codigo_da_troca() from public, anon;
grant execute on function public.reenviar_codigo_da_troca() to authenticated;

select cron.schedule('tatu-limpar-trocas', '55 4 * * *',
  $$delete from private.trocas_email where criado_em < now() - interval '1 day'$$);
