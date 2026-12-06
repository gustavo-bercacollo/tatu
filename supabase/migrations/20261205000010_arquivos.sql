-- Fase 5: fotos e arquivos no Storage. Tudo privado: só baixa quem pode
-- ver (o app manda a sessão). Pastas:
--   pedidos/{pedido}/...      fotos do pedido (RN-139, RN-310)
--   chat/{pedido}/...         fotos do chat (RN-119)
--   perfil/{pessoa}/...       foto do perfil (RN-05)
--   verificacao/{pessoa}/...  documento e selfie (RN-06; só a equipe vê)
-- Fotos de trabalhos (RN-67) e moderação de verdade (RN-120) ficam para
-- depois.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('pedidos', 'pedidos', false, 10485760,
   array['image/jpeg','image/png','image/webp','image/heic','application/pdf']),
  ('chat', 'chat', false, 10485760,
   array['image/jpeg','image/png','image/webp','image/heic']),
  ('perfil', 'perfil', false, 5242880,
   array['image/jpeg','image/png','image/webp']),
  ('verificacao', 'verificacao', false, 10485760,
   array['image/jpeg','image/png'])
on conflict (id) do nothing;

-- As regras do Storage rodam com o papel de quem chama (não como as
-- funções do banco): precisam poder usar esta função, criada depois do
-- grant geral de 20261204000002_seguranca.sql.
grant execute on function private.papel_no_pedido(uuid) to authenticated;

-- Pasta de cima do caminho como uuid (nulo se não for).
create function private.pasta(nome text) returns uuid
language plpgsql immutable set search_path = '' as $$
begin
  return split_part(nome, '/', 1)::uuid;
exception when others then
  return null;
end $$;

-- Quem vê as fotos do pedido: o cliente, quem atende e quem recebeu o
-- chamado (RN-310: antes de aceitar).
create function private.posso_ver_pedido(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.papel_no_pedido(p) is not null
    or exists (select 1 from public.chamados c
               where c.pedido_id = p
                 and c.profissional_id = private.minha_pessoa())
$$;

create policy pedidos_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'pedidos'
              and private.papel_no_pedido(private.pasta(name)) = 'cliente');
create policy pedidos_ver on storage.objects for select to authenticated
  using (bucket_id = 'pedidos' and private.posso_ver_pedido(private.pasta(name)));

create policy chat_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'chat'
              and private.papel_no_pedido(private.pasta(name)) is not null);
create policy chat_ver on storage.objects for select to authenticated
  using (bucket_id = 'chat'
         and private.papel_no_pedido(private.pasta(name)) is not null);

create policy perfil_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'perfil'
              and private.pasta(name) = private.minha_pessoa());
create policy perfil_ver on storage.objects for select to authenticated
  using (bucket_id = 'perfil' and private.pasta(name) = private.minha_pessoa());
create policy perfil_apagar on storage.objects for delete to authenticated
  using (bucket_id = 'perfil' and private.pasta(name) = private.minha_pessoa());

-- Documento e selfie: a pessoa só envia; ver, só a equipe (painel).
create policy verificacao_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'verificacao'
              and private.pasta(name) = private.minha_pessoa());

-- ------------------------------------------------------------------
-- Fotos do pedido. Nulo = o cliente ainda está enviando; [] = sem fotos.
alter table public.pedidos add column anexos jsonb
  check (anexos is null or (jsonb_typeof(anexos) = 'array'
                            and jsonb_array_length(anexos) <= 5)); -- RN-139

-- O cliente informa as fotos que enviou (uma vez, logo depois de criar).
create function public.anexar_ao_pedido(p_pedido uuid, p_anexos jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  if jsonb_typeof(coalesce(p_anexos, '[]')) <> 'array'
     or jsonb_array_length(coalesce(p_anexos, '[]')) > 5
     or exists (select 1 from jsonb_array_elements(coalesce(p_anexos, '[]')) a
                where split_part(a->>'caminho', '/', 1) <> p_pedido::text) then
    raise exception 'anexos_invalidos';
  end if;
  update public.pedidos set anexos = coalesce(p_anexos, '[]')
    where id = p_pedido and anexos is null;
end $$;

-- As fotos do pedido para quem pode ver. "pronto" = falso enquanto o
-- cliente ainda envia (até 30 s depois de criar).
create function public.anexos_do_pedido(p_pedido uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  if not private.posso_ver_pedido(p_pedido) then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
  return jsonb_build_object(
    'pronto', d.anexos is not null or d.criado_em < now() - interval '30 seconds',
    'anexos', coalesce(d.anexos, '[]'::jsonb));
end $$;

-- ------------------------------------------------------------------
-- Foto do chat: mensagem com o caminho da foto e sem texto.
alter table public.mensagens drop constraint if exists mensagens_texto_check;
alter table public.mensagens
  add column anexo text,
  add constraint mensagens_texto_check check (
    char_length(texto) <= 4000
    and (char_length(texto) >= 1 or anexo is not null));

create function public.enviar_foto(p_pedido uuid, p_caminho text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  conversa uuid := private.conversa_do_pedido(p_pedido);
begin
  if private.papel_no_pedido(p_pedido) is null or conversa is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if split_part(p_caminho, '/', 1) <> p_pedido::text then
    raise exception 'anexos_invalidos';
  end if;
  if not private.posso_escrever(conversa, p_pedido) then
    raise exception 'chat_bloqueado';
  end if;
  insert into public.mensagens (conversa_id, autor_id, pedido_id, texto, anexo)
    values (conversa, private.minha_pessoa(), p_pedido, '', p_caminho);
end $$;

-- A conversa passa também o caminho da foto (o resto igual à de
-- 20261205000008_andamento.sql).
create or replace function public.conversa_do_pedido(p_pedido uuid, p_desde timestamptz)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  papel text := private.papel_no_pedido(p_pedido);
  d public.pedidos;
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
  return jsonb_build_object(
    'situacao', d.situacao,
    'mensagens', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'texto', m.texto, 'anexo', m.anexo,
        'criada_em', m.criada_em)
        order by m.criada_em)
      from public.mensagens m
      where m.pedido_id = p_pedido and m.autor_id is distinct from eu
        and m.criada_em >= coalesce(p_desde, '-infinity')), '[]'::jsonb),
    'propostas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', v.id, 'minha', v.autor_id = eu, 'tipo', v.tipo,
        'rodada', v.rodada, 'situacao', v.situacao,
        'visita_centavos', v.visita_centavos,
        'servico_centavos', v.servico_centavos, 'vale_ate', v.vale_ate)
        order by v.criada_em)
      from public.propostas v where v.pedido_id = p_pedido), '[]'::jsonb),
    'endereco', case when papel = 'profissional' and d.modo = 'local'
        and d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico',
                           'aguardando_confirmacao','concluido')
      then (select jsonb_build_object('rua', e.rua, 'complemento', e.complemento,
                                      'cidade', e.cidade)
            from public.enderecos_do_pedido e where e.pedido_id = p_pedido)
      end,
    'codigo', case when papel = 'cliente'
        and d.situacao in ('valor_confirmado','a_caminho','chegou')
      then d.codigo_porta end
  );
end $$;

-- ------------------------------------------------------------------
-- Foto ou avatar do perfil (RN-05). Caminho nulo = sem foto.
create function public.salvar_foto(p_caminho text, p_avatar text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_caminho is not null
     and split_part(p_caminho, '/', 1) <> private.minha_pessoa()::text then
    raise exception 'anexos_invalidos';
  end if;
  update public.pessoas set foto_url = p_caminho, avatar = p_avatar
    where id = private.minha_pessoa();
end $$;

-- Documento e selfie para a análise (RN-06).
alter table public.profissionais
  add column documento_frente text,
  add column documento_verso text,
  add column selfie text;

create function public.registrar_verificacao(p_frente text, p_verso text,
                                             p_selfie text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu text := private.minha_pessoa()::text;
begin
  if split_part(coalesce(p_frente, eu), '/', 1) <> eu
     or split_part(coalesce(p_verso, eu), '/', 1) <> eu
     or split_part(coalesce(p_selfie, eu), '/', 1) <> eu then
    raise exception 'anexos_invalidos';
  end if;
  update public.profissionais
    set documento_frente = coalesce(p_frente, documento_frente),
        documento_verso = coalesce(p_verso, documento_verso),
        selfie = coalesce(p_selfie, selfie)
    where pessoa_id = private.minha_pessoa();
  if not found then
    raise exception 'sem_cadastro';
  end if;
end $$;

revoke execute on function
  private.pasta(text), private.posso_ver_pedido(uuid),
  public.anexar_ao_pedido(uuid, jsonb), public.anexos_do_pedido(uuid),
  public.enviar_foto(uuid, text), public.salvar_foto(text, text),
  public.registrar_verificacao(text, text, text)
  from public, anon;
grant execute on function
  private.pasta(text), private.posso_ver_pedido(uuid),
  public.anexar_ao_pedido(uuid, jsonb), public.anexos_do_pedido(uuid),
  public.enviar_foto(uuid, text), public.salvar_foto(text, text),
  public.registrar_verificacao(text, text, text)
  to authenticated;
