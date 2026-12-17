-- 16/12/2026 (#206, RN-247/RN-350): custos da verificação.
-- Cada consulta já grava o custo (verificacoes.custo_centavos_usd; 0 no
-- modo de teste). Aqui: o preço da prova de vida na configuração, um teto
-- de consultas por dia para o Tatu inteiro (nada de consultas pagas em
-- laço), o alerta por e-mail quando o mês passa de um valor e a consulta
-- de custos por mês.

insert into public.configuracoes (chave, valor, sobre) values
  ('verif_preco_vida', 10, 'RN-357: prova de vida da selfie (centavos de US$)'),
  ('verif_limite_global_dia', 200, 'RN-350: consultas pagas por dia no Tatu inteiro (trava contra laço)'),
  ('verif_alerta_mes', 5000, 'RN-247: avisa o time quando o mês passar deste custo (centavos de US$; 5000 = US$ 50)')
on conflict (chave) do nothing;

-- Teto por pessoa (já existia) + teto do Tatu inteiro por dia.
create or replace function public.verificacao_preparar(p_tipo text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  eu uuid := private.minha_pessoa();
  hoje integer;
  todos integer;
begin
  if eu is null then
    raise exception 'sem_conta' using errcode = 'P0001';
  end if;
  if p_tipo not in ('cpf_receita', 'cpf_selfie', 'documento_selfie') then
    raise exception 'tipo_invalido' using errcode = 'P0001';
  end if;
  select count(*) into hoje from public.verificacoes
   where pessoa_id = eu and situacao <> 'erro'
     and criada_em > now() - interval '1 day';
  select count(*) into todos from public.verificacoes
   where situacao <> 'erro' and criada_em > now() - interval '1 day';
  return jsonb_build_object(
    'pessoa_id', eu,
    'ja_aprovado', exists (select 1 from public.verificacoes
                            where pessoa_id = eu and tipo = p_tipo
                              and situacao = 'aprovado'),
    'limite_atingido', hoje >= private.config('verif_limite_dia', 5)
                       or todos >= private.config('verif_limite_global_dia', 200),
    'preco', private.config('verif_preco_' || p_tipo, 0)
  );
end;
$$;
revoke all on function public.verificacao_preparar(text) from public, anon;
grant execute on function public.verificacao_preparar(text) to authenticated;

-- Custo do mês (centavos de US$), no fuso de Brasília.
create function private.custo_verificacao_mes(quando timestamptz default now())
returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum(custo_centavos_usd), 0)::bigint
    from public.verificacoes
   where date_trunc('month', criada_em at time zone 'America/Sao_Paulo')
       = date_trunc('month', quando at time zone 'America/Sao_Paulo')
$$;
revoke execute on function private.custo_verificacao_mes(timestamptz) from public;

-- Alerta: uma vez por mês, quando a soma cruza o valor configurado.
create or replace function private.avisar_time() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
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
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
    body := corpo,
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
  return new;
end $$;
revoke execute on function private.avisar_time() from public;

-- Consulta de custos por mês (a mesma de supabase/consultas/custos_verificacao.sql).
create view private.custos_verificacao_por_mes as
  select to_char(date_trunc('month', criada_em at time zone 'America/Sao_Paulo'), 'YYYY-MM') as mes,
         tipo,
         count(*) as consultas,
         count(*) filter (where custo_centavos_usd > 0) as pagas,
         round(sum(custo_centavos_usd) / 100.0, 2) as custo_usd
    from public.verificacoes
   group by 1, 2
   order by 1 desc, 2;
revoke all on private.custos_verificacao_por_mes from public, anon, authenticated;
