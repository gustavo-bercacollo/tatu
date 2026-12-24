-- SÓ PARA A SANDBOX (#382; docs/time-e-pipeline.md, seção 2). Não é migração:
-- nunca vai para o servidor de hoje nem para a produção. Quem roda é
-- `tool/sandbox.py`, que confere o número do projeto antes.
--
-- Mesmo rodado por engano em outro projeto, se recusa: lá existe endereço em
-- `private.servidor` ou conta que não é de robô (@robo.invalid).
--   psql -v projeto=<número> -f preparar.sql
\set ON_ERROR_STOP on
begin;

create or replace function private.exigir_sandbox() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if coalesce((select endereco from private.servidor), 'x') <> '' then
    raise exception 'nao_e_sandbox: este servidor chama funções de verdade';
  end if;
  if exists (select 1 from auth.users
             where email is null or email not like '%@robo.invalid') then
    raise exception 'nao_e_sandbox: há conta que não é de robô';
  end if;
end $$;
revoke execute on function private.exigir_sandbox() from public, anon, authenticated;

select private.exigir_sandbox();

create table if not exists private.sandbox (
  id boolean primary key default true check (id),
  projeto text not null,
  -- Senha de uma rodada de teste (só o resumo dela), para ler o código.
  token_hash bytea,
  token_vale_ate timestamptz
);
alter table private.sandbox enable row level security;
revoke all on private.sandbox from public, anon, authenticated;
insert into private.sandbox (projeto) values (:'projeto') on conflict do nothing;

create table if not exists private.sandbox_codigos (
  email text primary key,
  codigo text not null,
  em timestamptz not null default now()
);
alter table private.sandbox_codigos enable row level security;
revoke all on private.sandbox_codigos from public, anon, authenticated;

-- Gancho "Send Email" do Auth: guarda o código e não manda e-mail nenhum.
create or replace function public.sandbox_guardar_codigo(event jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform private.exigir_sandbox();
  insert into private.sandbox_codigos (email, codigo)
    values (lower(event->'user'->>'email'), event->'email_data'->>'token')
    on conflict (email) do update set codigo = excluded.codigo, em = now();
  return '{}'::jsonb;
end $$;
revoke execute on function public.sandbox_guardar_codigo(jsonb)
  from public, anon, authenticated;
grant execute on function public.sandbox_guardar_codigo(jsonb) to supabase_auth_admin;

-- O teste lê o código com a senha da rodada (`tool/sandbox.py token`).
create or replace function public.sandbox_codigo(p_email text, p_token text)
returns text
language plpgsql security definer set search_path = '' as $$
begin
  perform private.sandbox_token(p_token);
  return (select codigo from private.sandbox_codigos
          where email = lower(p_email) and em > now() - interval '10 minutes');
end $$;
revoke execute on function public.sandbox_codigo(text, text) from public;
grant execute on function public.sandbox_codigo(text, text) to anon, authenticated;

-- Recado entre os dois robôs (#399): o cliente lê o código da porta na tela e
-- conta ao profissional, como na vida real.
create table if not exists private.sandbox_recados (
  chave text primary key,
  valor text not null
);
alter table private.sandbox_recados enable row level security;
revoke all on private.sandbox_recados from public, anon, authenticated;

create or replace function private.sandbox_token(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.exigir_sandbox();
  if not exists (select 1 from private.sandbox
                 where token_hash = sha256(convert_to(p_token, 'UTF8'))
                   and token_vale_ate > now()) then
    raise exception 'token_invalido';
  end if;
end $$;
revoke execute on function private.sandbox_token(text) from public, anon, authenticated;

create or replace function public.sandbox_dizer(p_chave text, p_valor text, p_token text)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.sandbox_token(p_token);
  insert into private.sandbox_recados values (left(p_chave, 40), left(p_valor, 200))
    on conflict (chave) do update set valor = excluded.valor;
end $$;
create or replace function public.sandbox_ouvir(p_chave text, p_token text) returns text
language plpgsql security definer set search_path = '' as $$
begin
  perform private.sandbox_token(p_token);
  return (select valor from private.sandbox_recados where chave = p_chave);
end $$;
revoke execute on function public.sandbox_dizer(text, text, text),
  public.sandbox_ouvir(text, text) from public;
grant execute on function public.sandbox_dizer(text, text, text),
  public.sandbox_ouvir(text, text) to anon, authenticated;

-- Conta inventada, já com os Termos aceitos.
create or replace function private.sandbox_conta(
  p_email text, p_nome text, p_cpf text, p_celular text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  a uuid := gen_random_uuid();
  p uuid;
begin
  insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      encrypted_password, confirmation_token, recovery_token,
      email_change_token_new, email_change_token_current, email_change)
    values ('00000000-0000-0000-0000-000000000000', a, 'authenticated',
      'authenticated', p_email, now(),
      '{"provider":"email","providers":["email"]}', '{}', now(), now(),
      '', '', '', '', '', '');
  insert into auth.identities (provider_id, user_id, identity_data, provider,
      last_sign_in_at, created_at, updated_at)
    values (a::text, a, jsonb_build_object('sub', a, 'email', p_email,
      'email_verified', true), 'email', now(), now(), now());
  select pessoa_id into strict p from public.acessos where auth_id = a;
  update public.pessoas set nome = p_nome, cpf = p_cpf, celular = p_celular,
    nascimento = '1990-01-15', genero = 'nao_dizer' where id = p;
  insert into public.aceites (pessoa_id, tipo, versao_termos, versao_politica)
    values (p, 'cliente', '999.0', '999.0'), (p, 'profissional', '999.0', '999.0');
  return p;
end $$;
revoke execute on function private.sandbox_conta(text, text, text, text)
  from public, anon, authenticated;

-- Volta ao zero: apaga tudo e recria um cliente e um profissional aprovado.
create or replace function private.sandbox_zerar(p_projeto text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  tabelas text;
  p uuid;
begin
  perform private.exigir_sandbox();
  if p_projeto is null
     or p_projeto is distinct from (select projeto from private.sandbox) then
    raise exception 'nao_e_sandbox: o número do projeto não bate';
  end if;
  -- Ficam só os números e listas que vêm das migrações.
  select string_agg(format('%I.%I', schemaname, tablename), ', ') into tabelas
    from pg_catalog.pg_tables
    where schemaname in ('public', 'private')
      and schemaname || '.' || tablename not in (
        'public.configuracoes', 'public.profissoes_reguladas',
        'private.ajustes', 'private.servidor', 'private.sandbox');
  execute 'truncate ' || tabelas;
  delete from auth.users;
  perform set_config('storage.allow_delete_query', 'true', true);
  delete from storage.objects;

  -- Nada pago nem de fora: IA, antecedentes e rotas desligados.
  update public.configuracoes set valor = 0
    where chave in ('ia_haiku_ligada', 'verif_antecedentes_ligado', 'rotas_dia_total');

  p := private.sandbox_conta('cliente@robo.invalid', 'Clara Teste da Silva',
    '52998224725', '11900000001');
  -- CPF já conferido, para chamar sem o Didit (funcoes/verificar-identidade.ts).
  insert into public.verificacoes (pessoa_id, tipo, situacao)
    values (p, 'cpf_receita', 'aprovado');
  -- Sem a busca do Google: o endereço já está em uso, no lugar onde os
  -- celulares virtuais estão (app/maestro/).
  insert into public.enderecos (pessoa_id, chave, dados) values (p, 'casa',
    '{"id":"casa","nome":"Casa","tipo":"casa","rua":"Avenida Paulista, 1000",
      "bairro":"Bela Vista","complemento":"","cidade":"São Paulo",
      "lat":-23.5614,"lng":-46.6559}');
  insert into public.enderecos_em_uso (pessoa_id, dados)
    select pessoa_id, dados from public.enderecos where pessoa_id = p;
  p := private.sandbox_conta('profissional@robo.invalid', 'Paulo Teste de Souza',
    '11144477735', '11900000002');
  insert into public.profissionais (pessoa_id, verificacao, pix_tipo, chave_pix, sobre)
    values (p, 'aprovada', 'cpf', '11144477735', 'Conta inventada para os testes.');
  insert into public.profissoes_do_profissional
      (profissional_id, profissao, especialidades, situacao, ordem)
    values (p, 'Encanador', '{}', 'liberada', 0);
  return 'sandbox zerada: ' || (select count(*) from auth.users) || ' contas';
end $$;
revoke execute on function private.sandbox_zerar(text) from public, anon, authenticated;
commit;
