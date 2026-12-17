-- 16/12/2026 (#202, RN-357): Painel do time no navegador.
-- Toda a segurança fica aqui, no servidor: o painel só mostra o que estas
-- funções devolvem, e elas só respondem para quem é do time. Conta comum
-- recebe 'sem_acesso' e não lê nada (nem as fotos da verificação).

-- ---------------------------------------------------------------------
-- 1. Quem é do time: pelo e-mail do login (confirmado pelo código).
-- ---------------------------------------------------------------------
create table public.time_tatu (
  email text primary key check (email = lower(btrim(email))),
  nome text not null,
  desde timestamptz not null default now()
);
alter table public.time_tatu enable row level security;
-- Sem políticas: ninguém lê a tabela direto; só pelas funções abaixo.

insert into public.time_tatu (email, nome) values
  ('gustavo@apptatu.com.br', 'Gustavo')
on conflict (email) do nothing;

create function private.sou_do_time() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.time_tatu t
                 where t.email = lower(coalesce(auth.jwt() ->> 'email', '')))
$$;
revoke execute on function private.sou_do_time() from public;
grant execute on function private.sou_do_time() to authenticated;

-- O painel pergunta logo depois do código: entra ou "Esta conta não tem
-- acesso ao painel." (P1).
create function public.painel_quem_sou() returns jsonb
language sql stable security definer set search_path = '' as $$
  select case when private.sou_do_time() then
    (select jsonb_build_object('time', true, 'nome', t.nome, 'email', t.email)
       from public.time_tatu t
      where t.email = lower(auth.jwt() ->> 'email'))
  else jsonb_build_object('time', false) end
$$;
revoke execute on function public.painel_quem_sou() from public, anon;
grant execute on function public.painel_quem_sou() to authenticated;

-- ---------------------------------------------------------------------
-- 2. Decisões: quem, quando, o quê e por quê (RN-357; LGPD art. 20).
-- ---------------------------------------------------------------------
create table public.decisoes_revisao (
  id bigint generated always as identity primary key,
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  decisao text not null check (decisao in ('aprovar', 'pedir_selfie', 'recusar')),
  motivo text,
  decidido_por text not null,            -- e-mail de quem decidiu
  decidido_em timestamptz not null default now(),
  check (decisao <> 'recusar' or length(btrim(coalesce(motivo, ''))) > 0)
);
create index decisoes_revisao_pessoa on public.decisoes_revisao (pessoa_id, decidido_em desc);
alter table public.decisoes_revisao enable row level security;

-- CPF para a tela: só os 6 do meio (P2: "CPF ···.456.789-··").
create function private.cpf_mascarado(c text) returns text
language sql immutable set search_path = '' as $$
  select case when c ~ '^[0-9]{11}$'
    then '···.' || substr(c, 4, 3) || '.' || substr(c, 7, 3) || '-··'
    else '—' end
$$;

-- Motivo do caso: o último resultado em dúvida (ou a falha do fornecedor).
create function private.motivo_do_caso(p uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select jsonb_build_object('tipo', v.tipo, 'situacao', v.situacao,
                              'motivo', v.resultado ->> 'motivo',
                              'outcome', v.resultado ->> 'outcome_code',
                              'rosto', v.resultado ->> 'rosto',
                              'em', v.criada_em)
      from public.verificacoes v
     where v.pessoa_id = p and v.tipo in ('cpf_selfie', 'documento_selfie', 'antecedentes')
     order by v.criada_em desc limit 1), '{}'::jsonb)
$$;
revoke execute on function private.motivo_do_caso(uuid), private.cpf_mascarado(text) from public;

-- ---------------------------------------------------------------------
-- 3. Fila (P2): 'esperando' = cadastros em análise; 'decididos' = últimas
--    decisões. Prazo = entrada + 1 dia útil (a mesma conta do Início).
-- ---------------------------------------------------------------------
create function public.casos_revisao(p_aba text default 'esperando') returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  if p_aba = 'decididos' then
    return coalesce((
      select jsonb_agg(x order by x.decidido_em desc) from (
        select d.pessoa_id, pe.nome, private.cpf_mascarado(pe.cpf) as cpf,
               d.decisao, d.motivo, d.decidido_por, d.decidido_em
          from public.decisoes_revisao d
          join public.pessoas pe on pe.id = d.pessoa_id
         order by d.decidido_em desc limit 100) x), '[]'::jsonb);
  end if;
  return coalesce((
    select jsonb_agg(x order by x.entrou) from (
      select f.pessoa_id, pe.nome, private.cpf_mascarado(pe.cpf) as cpf,
             'profissional' as tipo,
             private.motivo_do_caso(f.pessoa_id) as motivo,
             coalesce(f.verificacao_desde, f.criado_em) as entrou,
             private.mais_um_dia_util(coalesce(f.verificacao_desde, f.criado_em)) as prazo
        from public.profissionais f
        join public.pessoas pe on pe.id = f.pessoa_id
       where f.verificacao = 'em_analise') x), '[]'::jsonb);
end $$;
revoke execute on function public.casos_revisao(text) from public, anon;
grant execute on function public.casos_revisao(text) to authenticated;

-- ---------------------------------------------------------------------
-- 4. Caso (P3): dados, conferências, fotos (só os caminhos; o painel pede
--    um link temporário ao Storage) e histórico.
-- ---------------------------------------------------------------------
create function public.caso_revisao(p_pessoa uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  r jsonb;
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  select jsonb_build_object(
      'pessoa_id', f.pessoa_id,
      'nome', pe.nome,
      'cpf', private.cpf_mascarado(pe.cpf),
      'verificacao', f.verificacao,
      'entrou', coalesce(f.verificacao_desde, f.criado_em),
      'prazo', private.mais_um_dia_util(coalesce(f.verificacao_desde, f.criado_em)),
      'motivo', private.motivo_do_caso(f.pessoa_id),
      'profissoes', coalesce((select jsonb_agg(pp.profissao order by pp.profissao)
                                from public.profissoes_do_profissional pp
                               where pp.profissional_id = f.pessoa_id), '[]'::jsonb),
      'fotos', jsonb_build_object('selfie', f.selfie,
                                  'frente', f.documento_frente,
                                  'verso', f.documento_verso),
      'conferencias', coalesce((select jsonb_agg(jsonb_build_object(
                                   'tipo', v.tipo, 'situacao', v.situacao,
                                   'resultado', v.resultado, 'sessao', v.sessao_didit,
                                   'em', v.criada_em) order by v.criada_em)
                                  from public.verificacoes v
                                 where v.pessoa_id = f.pessoa_id), '[]'::jsonb),
      'decisoes', coalesce((select jsonb_agg(jsonb_build_object(
                               'decisao', d.decisao, 'motivo', d.motivo,
                               'por', d.decidido_por, 'em', d.decidido_em)
                               order by d.decidido_em)
                              from public.decisoes_revisao d
                             where d.pessoa_id = f.pessoa_id), '[]'::jsonb))
    into r
    from public.profissionais f
    join public.pessoas pe on pe.id = f.pessoa_id
   where f.pessoa_id = p_pessoa;
  if r is null then
    raise exception 'caso_nao_encontrado';
  end if;
  return r;
end $$;
revoke execute on function public.caso_revisao(uuid) from public, anon;
grant execute on function public.caso_revisao(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 5. Decidir (P3/P4). Aprovar libera os chamados; pedir selfie libera
--    mais uma tentativa; recusar exige motivo. O aviso no celular sai pelo
--    gatilho `aviso_verificacao` (20261216000004).
-- ---------------------------------------------------------------------
create function public.decidir_caso(p_pessoa uuid, p_decisao text, p_motivo text default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  quem text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  if p_decisao not in ('aprovar', 'pedir_selfie', 'recusar') then
    raise exception 'decisao_invalida';
  end if;
  if p_decisao = 'recusar' and length(btrim(coalesce(p_motivo, ''))) = 0 then
    raise exception 'motivo_obrigatorio';
  end if;
  update public.profissionais
     set verificacao = case p_decisao when 'aprovar' then 'aprovada'
                                      when 'pedir_selfie' then 'recusada_corrigivel'
                                      else 'recusada_definitiva' end
   where pessoa_id = p_pessoa and verificacao = 'em_analise';
  if not found then
    raise exception 'caso_ja_decidido';
  end if;
  insert into public.decisoes_revisao (pessoa_id, decisao, motivo, decidido_por)
    values (p_pessoa, p_decisao, nullif(btrim(coalesce(p_motivo, '')), ''), quem);
end $$;
revoke execute on function public.decidir_caso(uuid, text, text) from public, anon;
grant execute on function public.decidir_caso(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------
-- 6. Fotos da verificação: só o time vê (link temporário pelo Storage).
-- ---------------------------------------------------------------------
create policy verificacao_time_ver on storage.objects for select to authenticated
  using (bucket_id = 'verificacao' and private.sou_do_time());

-- ---------------------------------------------------------------------
-- 7. Aviso por e-mail ao time quando entra um caso em dúvida (Edge
--    Function `avisar-time`, pelo Resend; mesmo segredo dos avisos).
-- ---------------------------------------------------------------------
create function private.avisar_time() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  if new.situacao <> 'duvida' then
    return new;
  end if;
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
    body := jsonb_build_object('pessoa_id', new.pessoa_id, 'tipo', new.tipo),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
  return new;
end $$;
revoke execute on function private.avisar_time() from public;

create trigger avisar_time
  after insert on public.verificacoes
  for each row execute function private.avisar_time();

-- A função do e-mail lê só isto (com a chave de serviço): nome e e-mails.
create function public.dados_aviso_time(p_pessoa uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'nome', (select nome from public.pessoas where id = p_pessoa),
    'emails', coalesce((select jsonb_agg(email) from public.time_tatu), '[]'::jsonb))
$$;
revoke execute on function public.dados_aviso_time(uuid) from public, anon, authenticated;
grant execute on function public.dados_aviso_time(uuid) to service_role;
