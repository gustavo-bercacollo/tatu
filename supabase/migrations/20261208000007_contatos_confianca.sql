-- 08/12/2026 (issue #82, RN-53, RN-329, RN-330): contatos de confiança na
-- conta. Antes ficavam só no celular e sumiam ao abrir o app de novo.
--
-- Do contato o Tatu guarda só nome, celular e relação (RN-330), e apaga
-- tudo quando ele sai da lista. O SMS ainda não sai de verdade: vai para a
-- fila 'sms_saida' marcado como 'simulado' (interface falsa, como o
-- pagamento). Quando houver um serviço de SMS, uma Edge Function lê a fila,
-- envia e chama contato_respondeu_sair quando a resposta for SAIR.

-- ---------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------

create table public.contatos_confianca (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  nome text not null check (length(btrim(nome)) between 1 and 60),
  -- DDD + 9 dígitos, sem o +55.
  celular text not null check (celular ~ '^[1-9]{2}9[0-9]{8}$'),
  relacao text not null check (relacao in
    ('mãe', 'pai', 'irmã', 'irmão', 'cônjuge', 'amiga', 'amigo', 'outro')),
  sms_enviado_em timestamptz,
  criado_em timestamptz not null default now(),
  unique (pessoa_id, celular)
);
create index on public.contatos_confianca (celular);

-- RLS: cada pessoa vê só os seus contatos. Gravar, só pelas funções.
alter table public.contatos_confianca enable row level security;
grant select on public.contatos_confianca to authenticated;
create policy ver_os_proprios on public.contatos_confianca
  for select to authenticated
  using (pessoa_id = (select private.minha_pessoa()));

-- Fila de SMS. Apagada junto com o contato.
create table public.sms_saida (
  id uuid primary key default gen_random_uuid(),
  contato_id uuid not null
    references public.contatos_confianca (id) on delete cascade,
  celular text not null,
  texto text not null,
  situacao text not null default 'simulado'
    check (situacao in ('simulado', 'na_fila', 'enviado', 'falhou')),
  criado_em timestamptz not null default now()
);
create index on public.sms_saida (celular, criado_em desc);
alter table public.sms_saida enable row level security;

-- Quem respondeu SAIR não volta para a lista da mesma pessoa por 30 dias
-- (RN-330). Guarda só o resumo (hash) do número, não o número.
create table public.contatos_bloqueados (
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  celular_hash text not null,
  ate timestamptz not null,
  primary key (pessoa_id, celular_hash)
);
alter table public.contatos_bloqueados enable row level security;

-- ---------------------------------------------------------------------
-- Funções de apoio
-- ---------------------------------------------------------------------

create function private.hash_celular(p text) returns text
language sql immutable set search_path = '' as $$
  select encode(pg_catalog.sha256(convert_to(p, 'UTF8')), 'hex')
$$;

-- Os 11 dígitos de um celular (aceita máscara e +55).
create function private.so_celular(p text) returns text
language sql immutable set search_path = '' as $$
  select right(regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g'), 11)
$$;

-- O contato em JSON, como o app lê.
create function private.contato_json(c public.contatos_confianca)
returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'id', c.id, 'nome', c.nome, 'celular', c.celular,
    'relacao', c.relacao, 'sms_enviado_em', c.sms_enviado_em)
$$;

-- Interface falsa do SMS: só põe na fila como 'simulado'.
create function private.enviar_sms(p_contato uuid, p_celular text, p_texto text)
returns void
language sql security definer set search_path = '' as $$
  insert into public.sms_saida (contato_id, celular, texto)
    values (p_contato, p_celular, p_texto)
$$;

-- ---------------------------------------------------------------------
-- Funções do app
-- ---------------------------------------------------------------------

create function public.meus_contatos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(private.contato_json(c) order by c.criado_em),
                  '[]'::jsonb)
  from public.contatos_confianca c
  where c.pessoa_id = private.minha_pessoa()
$$;

-- RN-329: adiciona e manda o SMS da RN-330.
create function public.adicionar_contato(
  p_nome text, p_celular text, p_relacao text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  cel text := private.so_celular(p_celular);
  v_nome text := btrim(coalesce(p_nome, ''));
  quem public.pessoas;
  primeiro text;
  pronome text;
  v_ate timestamptz;
  c public.contatos_confianca;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if length(v_nome) = 0 or length(v_nome) > 60 then
    raise exception 'nome_invalido';
  end if;
  if cel !~ '^[1-9]{2}9[0-9]{8}$' then
    raise exception 'celular_invalido';
  end if;
  if p_relacao not in
    ('mãe', 'pai', 'irmã', 'irmão', 'cônjuge', 'amiga', 'amigo', 'outro') then
    raise exception 'relacao_invalida';
  end if;
  select * into quem from public.pessoas where id = eu;
  if private.so_celular(quem.celular) = cel then
    raise exception 'proprio_numero';
  end if;
  if exists (select 1 from public.contatos_confianca
             where pessoa_id = eu and celular = cel) then
    raise exception 'contato_repetido';
  end if;
  -- RN-53: até 5.
  if (select count(*) from public.contatos_confianca where pessoa_id = eu) >= 5
  then
    raise exception 'contatos_demais';
  end if;
  select b.ate into v_ate from public.contatos_bloqueados b
    where b.pessoa_id = eu and b.celular_hash = private.hash_celular(cel)
      and b.ate > now();
  if found then
    raise exception 'contato_bloqueado' using detail = v_ate::text;
  end if;

  insert into public.contatos_confianca (pessoa_id, nome, celular, relacao)
    values (eu, v_nome, cel, p_relacao)
  returning * into c;

  -- RN-330. Sem gênero informado, repete o primeiro nome.
  primeiro := coalesce(nullif(split_part(btrim(coalesce(quem.nome, '')), ' ', 1),
                              ''), 'Uma pessoa');
  pronome := case quem.genero
    when 'mulher' then 'ela' when 'homem' then 'ele' else primeiro end;
  perform private.enviar_sms(c.id, cel,
    primeiro || ' adicionou você como contato de confiança no Tatu. '
    || 'Você só recebe mensagens se ' || pronome
    || ' pedir ajuda ou compartilhar um atendimento com você. '
    || 'Não quer? Responda SAIR.');
  update public.contatos_confianca set sms_enviado_em = now()
    where id = c.id returning * into c;
  return private.contato_json(c);
end $$;

create function public.remover_contato(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.contatos_confianca
  where id = p_id and pessoa_id = private.minha_pessoa()
$$;

-- RN-330: resposta SAIR. Chamada pelo serviço de SMS (só com a chave de
-- serviço; o app não pode). Tira o número da lista de quem mandou o último
-- SMS para ele, bloqueia por 30 dias e avisa a pessoa.
create function public.contato_respondeu_sair(p_celular text) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  cel text := private.so_celular(p_celular);
  c public.contatos_confianca;
  texto text;
begin
  select k.* into c
  from public.sms_saida s
  join public.contatos_confianca k on k.id = s.contato_id
  where s.celular = cel
  order by s.criado_em desc
  limit 1;
  if not found then
    return false;
  end if;

  delete from public.contatos_confianca where id = c.id;
  insert into public.contatos_bloqueados (pessoa_id, celular_hash, ate)
    values (c.pessoa_id, private.hash_celular(cel), now() + interval '30 days')
  on conflict (pessoa_id, celular_hash)
    do update set ate = excluded.ate;

  texto := c.nome || ' saiu dos seus contatos de confiança';
  perform private.avisar_tatu(c.pessoa_id, 'cliente', 'contato-saiu-' || c.id,
    jsonb_build_object('resumo', texto, 'texto', texto || '.'));
  if exists (select 1 from public.profissionais
             where pessoa_id = c.pessoa_id) then
    perform private.avisar_tatu(c.pessoa_id, 'profissional',
      'contato-saiu-' || c.id,
      jsonb_build_object('resumo', texto, 'texto', texto || '.'));
  end if;
  return true;
end $$;

revoke execute on function
  public.meus_contatos(), public.adicionar_contato(text, text, text),
  public.remover_contato(uuid), public.contato_respondeu_sair(text)
  from public, anon, authenticated;
grant execute on function
  public.meus_contatos(), public.adicionar_contato(text, text, text),
  public.remover_contato(uuid)
  to authenticated;
grant execute on function public.contato_respondeu_sair(text) to service_role;
