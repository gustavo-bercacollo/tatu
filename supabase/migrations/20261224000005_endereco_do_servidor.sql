-- Passo 1 de 6, parte C (#382): o banco não tem mais o endereço do servidor
-- escrito nas funções. Ele fica em `private.servidor`:
--   * no servidor de hoje, o mesmo endereço de sempre: nada muda;
--   * em projeto novo (sandbox), vazio: nenhuma função é chamada, então
--     e-mail, aviso no celular, time e antecedentes não saem de lá.
-- As 8 funções abaixo são as mesmas de antes; só a chamada mudou.
-- Produção (#106): depois das migrações, pôr o endereço dela:
--   update private.servidor set endereco = 'https://<projeto>.supabase.co';

create table private.servidor (
  id boolean primary key default true check (id),
  endereco text not null default ''
    check (endereco = '' or endereco ~ '^https://[a-z0-9.-]+$')
);
alter table private.servidor enable row level security;
revoke all on private.servidor from public, anon, authenticated;

-- Só o servidor de hoje já tem contas quando esta migração roda; num projeto
-- criado do zero, a tabela está vazia.
insert into private.servidor (endereco)
  select case when exists (select 1 from public.pessoas)
              then 'https://qtnbnzkitctrywskjlcj.supabase.co' else '' end;

-- Chama uma Edge Function deste mesmo projeto. Sem endereço, não faz nada.
create function private.chamar_servidor(
  p_funcao text, p_corpo jsonb, p_espera integer default 10000
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  base text := (select endereco from private.servidor);
  segredo text;
begin
  if coalesce(base, '') = '' then
    return;
  end if;
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := base || '/functions/v1/' || p_funcao,
    body := p_corpo,
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := p_espera);
end $$;
revoke execute on function private.chamar_servidor(text, jsonb, integer)
  from public, anon, authenticated;

create or replace function private.mandar_avisos() returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.chamar_servidor('enviar-avisos',
    '{}'::jsonb);
end $$;

create or replace function private.avisar_time() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  limite bigint := private.config('verif_alerta_mes', 5000);
  total bigint;
  corpo jsonb;
begin
  if new.situacao = 'duvida' then
    corpo := jsonb_build_object('pessoa_id', new.pessoa_id, 'tipo', new.tipo);
  elsif new.custo_centavos_usd > 0 then
    total := private.custo_verificacao_mes(new.criada_em);
    if total >= limite and total - new.custo_centavos_usd < limite then
      corpo := jsonb_build_object('alerta_custo', total, 'limite', limite);
    end if;
  end if;
  if corpo is null then
    return new;
  end if;
  perform private.chamar_servidor('avisar-time',
    corpo);
  return new;
end $$;

create or replace function private.renovar_antecedentes() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.config('verif_antecedentes_ligado', 0) <> 1 then
    return;
  end if;
  perform private.chamar_servidor('renovar-antecedentes',
    '{}'::jsonb, 60000);
end $$;

create or replace function private.avisar_time_suporte() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.chamar_servidor('avisar-time',
    jsonb_build_object('suporte_caso', new.id, 'assunto', new.assunto,
                               'prioridade', new.prioridade, 'pessoa_id', new.pessoa_id));
  return new;
end $$;

create or replace function public.enviar_sugestao(
  p_modo text, p_tipo text, p_texto text, p_print text,
  p_versao text, p_aparelho text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  nova uuid;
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
    perform private.chamar_servidor('avisar-time',
    jsonb_build_object('sugestao', nova, 'pessoa_id', eu,
                                 'texto', left(trim(p_texto), 300)));
  end if;
end $$;

create or replace function private.avisar_time_retorno() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.chamar_servidor('avisar-time',
    jsonb_build_object('retorno', new.id, 'pessoa_id', new.cliente_id,
      'tipo', case when new.situacao = 'tatu_decide' then 'decisao' else 'revisao' end));
  return new;
end $$;

create or replace function private.avisar_time_alerta() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.chamar_servidor('avisar-time',
    jsonb_build_object('alerta', new.id, 'pessoa_id', new.pessoa_id));
  return new;
exception when others then
  raise warning 'alerta %: e-mail ao time falhou: %', new.id, sqlerrm;
  return new;
end $$;

create or replace function private.mandar_codigo_da_troca(p_auth uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.chamar_servidor('enviar-email',
    jsonb_build_object('troca', p_auth));
end $$;
