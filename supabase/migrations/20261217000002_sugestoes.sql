-- 17/12/2026 (#231, RN-173): "Enviar sugestão" chega ao Painel do time.
-- Novas → (lida) → Guardadas ou Arquivadas. Arquivar apaga o print (o
-- painel apaga no Storage); o texto arquivado some sozinho em 90 dias.
-- "Apagar agora" para spam. "Algo não funciona" manda e-mail ao time.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('sugestoes', 'sugestoes', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

-- A pessoa só envia na própria pasta; ver e apagar, só o time.
create policy sugestoes_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'sugestoes' and private.pasta(name) = private.minha_pessoa());
create policy sugestoes_ver_time on storage.objects for select to authenticated
  using (bucket_id = 'sugestoes' and private.sou_do_time());
create policy sugestoes_apagar_time on storage.objects for delete to authenticated
  using (bucket_id = 'sugestoes' and private.sou_do_time());

create table public.sugestoes (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid references public.pessoas (id) on delete set null,
  modo text not null check (modo in ('cliente', 'profissional')),
  tipo text not null check (tipo in ('ideia', 'algo_nao_funciona', 'outro')),
  texto text not null check (char_length(texto) between 1 and 500),
  print text,
  versao text,
  aparelho text,
  situacao text not null default 'nova'
    check (situacao in ('nova', 'lida', 'guardada', 'arquivada')),
  mexida_por text,
  criada_em timestamptz not null default now(),
  atualizada_em timestamptz not null default now()
);
create index sugestoes_fila on public.sugestoes (situacao, criada_em desc);
alter table public.sugestoes enable row level security;
revoke all on public.sugestoes from anon, authenticated;

insert into public.configuracoes (chave, valor, sobre) values
  ('sugestoes_dia', 5, 'RN-173: sugestões por pessoa por dia'),
  ('sugestoes_arquivadas_dias', 90, 'RN-173: dias até apagar a sugestão arquivada')
on conflict (chave) do nothing;

-- App: envia. O print já subiu para sugestoes/<pessoa>/...
create function public.enviar_sugestao(
  p_modo text, p_tipo text, p_texto text, p_print text,
  p_versao text, p_aparelho text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  nova uuid;
  segredo text;
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if p_modo not in ('cliente', 'profissional')
     or p_tipo not in ('ideia', 'algo_nao_funciona', 'outro')
     or char_length(trim(coalesce(p_texto, ''))) not between 1 and 500
     or (p_print is not null and split_part(p_print, '/', 1) <> eu::text) then
    raise exception 'dados_invalidos';
  end if;
  perform private.checar_limite('sugestao', eu::text,
    private.config('sugestoes_dia', 5), 0, 'muitas_sugestoes');
  perform private.contar_uso('sugestao', eu::text);
  insert into public.sugestoes (pessoa_id, modo, tipo, texto, print, versao, aparelho)
    values (eu, p_modo, p_tipo, trim(p_texto), p_print,
            left(p_versao, 30), left(p_aparelho, 60))
    returning id into nova;
  -- "Algo não funciona" costuma ser bug: e-mail ao time.
  if p_tipo = 'algo_nao_funciona' then
    select decrypted_secret into segredo from vault.decrypted_secrets
      where name = 'avisos_segredo';
    perform net.http_post(
      url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
      body := jsonb_build_object('sugestao', nova, 'pessoa_id', eu,
                                 'texto', left(trim(p_texto), 300)),
      headers := jsonb_build_object('Content-Type', 'application/json',
                                    'x-tatu-segredo', coalesce(segredo, '')),
      timeout_milliseconds := 10000);
  end if;
end $$;
revoke execute on function public.enviar_sugestao(text, text, text, text, text, text) from public, anon;
grant execute on function public.enviar_sugestao(text, text, text, text, text, text) to authenticated;

-- Painel: fila. p_aba: novas (nova e lida), guardadas, arquivadas.
create function public.painel_fila_sugestoes(p_aba text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select coalesce(jsonb_agg(x order by x.criada_em desc), '[]'::jsonb) from (
    select s.id, split_part(coalesce(p.nome, 'Conta apagada'), ' ', 1) as nome,
           s.modo, s.tipo, s.texto, s.print, s.versao, s.aparelho, s.situacao,
           s.criada_em
      from public.sugestoes s left join public.pessoas p on p.id = s.pessoa_id
     where case p_aba when 'novas' then s.situacao in ('nova', 'lida')
                      when 'guardadas' then s.situacao = 'guardada'
                      else s.situacao = 'arquivada' end
     limit 300) x);
end $$;

-- Painel: lida, guardada ou arquivada. Devolve o print, para o painel
-- apagar no Storage ao arquivar.
create function public.painel_mudar_sugestao(p_id uuid, p_situacao text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  pr text;
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  if p_situacao not in ('lida', 'guardada', 'arquivada') then raise exception 'dados_invalidos'; end if;
  select print into pr from public.sugestoes where id = p_id;
  update public.sugestoes
     set situacao = case when p_situacao = 'lida' and situacao <> 'nova'
                         then situacao else p_situacao end,
         print = case when p_situacao = 'arquivada' then null else print end,
         mexida_por = lower(coalesce(auth.jwt() ->> 'email', '')),
         atualizada_em = now()
   where id = p_id;
  return case when p_situacao = 'arquivada' then pr end;
end $$;

-- Painel: apagar agora (spam). Devolve o print para apagar no Storage.
create function public.painel_apagar_sugestao(p_id uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  pr text;
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  delete from public.sugestoes where id = p_id returning print into pr;
  return pr;
end $$;

revoke execute on function public.painel_fila_sugestoes(text),
  public.painel_mudar_sugestao(uuid, text), public.painel_apagar_sugestao(uuid)
  from public, anon;
grant execute on function public.painel_fila_sugestoes(text),
  public.painel_mudar_sugestao(uuid, text), public.painel_apagar_sugestao(uuid)
  to authenticated;

-- Arquivadas há mais de 90 dias somem (o print já saiu ao arquivar).
select cron.schedule('tatu-limpar-sugestoes', '30 4 * * *', $$
  delete from public.sugestoes
   where situacao = 'arquivada'
     and atualizada_em < now() - make_interval(
           days => private.config('sugestoes_arquivadas_dias', 90)::int)
$$);
