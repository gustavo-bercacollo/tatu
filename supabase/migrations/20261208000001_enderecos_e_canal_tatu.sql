-- 08/12/2026: endereços do cliente e canal do Tatu no servidor.
-- Antes os dois ficavam só na memória do app: ao abrir o app de novo (ou
-- trocar de celular) sumiam os endereços salvos, o endereço em uso e as
-- mensagens do Tatu (RN-115 a RN-117).

-- ---------------------------------------------------------------------
-- Endereços (RN-274, RN-327)
-- ---------------------------------------------------------------------

-- Endereços salvos (Casa, Trabalho, Outro). 'chave' é o id do app.
create table public.enderecos (
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  chave text not null check (length(chave) between 1 and 80),
  dados jsonb not null,
  atualizado_em timestamptz not null default now(),
  primary key (pessoa_id, chave)
);

-- Endereço em uso (o do topo da Home), salvo ou não.
create table public.enderecos_em_uso (
  pessoa_id uuid primary key references public.pessoas (id) on delete cascade,
  dados jsonb not null,
  atualizado_em timestamptz not null default now()
);

-- Só pelas funções abaixo.
alter table public.enderecos enable row level security;
alter table public.enderecos_em_uso enable row level security;

-- Cria ou troca um endereço salvo da pessoa logada (até 20).
create function public.salvar_endereco(p_chave text, p_dados jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if jsonb_typeof(p_dados) <> 'object' or length(p_dados::text) > 2000 then
    raise exception 'endereco_invalido';
  end if;
  if not exists (select 1 from public.enderecos
                 where pessoa_id = eu and chave = p_chave)
     and (select count(*) from public.enderecos where pessoa_id = eu) >= 20
  then
    raise exception 'enderecos_demais';
  end if;
  insert into public.enderecos (pessoa_id, chave, dados)
    values (eu, p_chave, p_dados)
  on conflict (pessoa_id, chave)
    do update set dados = excluded.dados, atualizado_em = now();
end $$;

create function public.excluir_endereco(p_chave text) returns void
language sql security definer set search_path = '' as $$
  delete from public.enderecos
  where pessoa_id = private.minha_pessoa() and chave = p_chave
$$;

-- Guarda o endereço em uso (nulo = nenhum).
create function public.usar_endereco(p_dados jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_dados is null then
    delete from public.enderecos_em_uso where pessoa_id = eu;
    return;
  end if;
  if jsonb_typeof(p_dados) <> 'object' or length(p_dados::text) > 2000 then
    raise exception 'endereco_invalido';
  end if;
  insert into public.enderecos_em_uso (pessoa_id, dados) values (eu, p_dados)
  on conflict (pessoa_id)
    do update set dados = excluded.dados, atualizado_em = now();
end $$;

-- Os endereços salvos (na ordem em que foram criados) e o em uso.
create function public.meus_enderecos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'salvos', coalesce((
      select jsonb_agg(dados order by atualizado_em)
      from public.enderecos where pessoa_id = private.minha_pessoa()
    ), '[]'::jsonb),
    'atual', (
      select dados from public.enderecos_em_uso
      where pessoa_id = private.minha_pessoa()
    )
  )
$$;

-- ---------------------------------------------------------------------
-- Canal do Tatu (RN-115 a RN-117)
-- ---------------------------------------------------------------------

-- Mensagens do Tatu. 'pessoa_id' nulo = para todos daquele perfil
-- (novidades); senão, só para aquela pessoa (boas-vindas e avisos). O
-- conteúdo é o da mensagem no app (título, texto, cartão, link).
create table public.mensagens_tatu (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid references public.pessoas (id) on delete cascade,
  perfil text not null check (perfil in ('cliente', 'profissional')),
  chave text not null,
  conteudo jsonb not null,
  em timestamptz not null default now()
);
create unique index on public.mensagens_tatu (pessoa_id, perfil, chave)
  where pessoa_id is not null;
create unique index on public.mensagens_tatu (perfil, chave)
  where pessoa_id is null;
create index on public.mensagens_tatu (pessoa_id, perfil);

-- Até quando cada pessoa leu o canal de cada perfil (não lidas).
create table public.leituras_canal_tatu (
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  perfil text not null check (perfil in ('cliente', 'profissional')),
  lido_em timestamptz not null,
  primary key (pessoa_id, perfil)
);

-- Só pelas funções abaixo (o app nunca escreve mensagens; RN-117).
alter table public.mensagens_tatu enable row level security;
alter table public.leituras_canal_tatu enable row level security;

-- RN-116: as boas-vindas da pessoa logada, uma vez por perfil. O app
-- manda o conteúdo (com o nome); só a chave 'boas-vindas' é aceita.
create function public.receber_boas_vindas(p_perfil text, p_conteudo jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if jsonb_typeof(p_conteudo) <> 'object' or length(p_conteudo::text) > 4000
  then
    raise exception 'mensagem_invalida';
  end if;
  insert into public.mensagens_tatu (pessoa_id, perfil, chave, conteudo)
    values (eu, p_perfil, 'boas-vindas', p_conteudo)
  on conflict (pessoa_id, perfil, chave) where pessoa_id is not null
    do nothing;
end $$;

-- O canal de um perfil da pessoa logada: as mensagens dela e as
-- novidades para todos publicadas depois que a conta foi criada, do mais
-- antigo ao mais novo, e até quando ela leu.
create function public.meu_canal_tatu(p_perfil text) returns jsonb
language sql stable security definer set search_path = '' as $$
  with eu as (
    select id, criada_em from public.pessoas
    where id = private.minha_pessoa()
  )
  select jsonb_build_object(
    'mensagens', coalesce((
      select jsonb_agg(jsonb_build_object(
          'chave', m.chave, 'em', m.em, 'conteudo', m.conteudo)
        order by m.em)
      from public.mensagens_tatu m, eu
      where m.perfil = p_perfil
        and (m.pessoa_id = eu.id
             or (m.pessoa_id is null and m.em >= eu.criada_em))
    ), '[]'::jsonb),
    'lido_em', (
      select l.lido_em from public.leituras_canal_tatu l, eu
      where l.pessoa_id = eu.id and l.perfil = p_perfil
    )
  )
$$;

-- Abriu o canal: tudo até agora fica lido.
create function public.ler_canal_tatu(p_perfil text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  insert into public.leituras_canal_tatu (pessoa_id, perfil, lido_em)
    values (eu, p_perfil, now())
  on conflict (pessoa_id, perfil) do update set lido_em = now();
end $$;

revoke execute on function
  public.salvar_endereco(text, jsonb), public.excluir_endereco(text),
  public.usar_endereco(jsonb), public.meus_enderecos(),
  public.receber_boas_vindas(text, jsonb), public.meu_canal_tatu(text),
  public.ler_canal_tatu(text)
  from public, anon;
grant execute on function
  public.salvar_endereco(text, jsonb), public.excluir_endereco(text),
  public.usar_endereco(jsonb), public.meus_enderecos(),
  public.receber_boas_vindas(text, jsonb), public.meu_canal_tatu(text),
  public.ler_canal_tatu(text)
  to authenticated;
