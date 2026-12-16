-- 16/12/2026 (#198): base da verificação de identidade (RN-357, RN-358).
-- Cada consulta ao fornecedor de verificação (Didit) vira uma linha em
-- `verificacoes`, gravada só pela função `verificar-identidade` (chave do
-- Didit só nela). A pessoa vê a situação das próprias verificações; o
-- resultado dos antecedentes nunca vai para o app (RN-358).
-- Nunca se guarda a resposta inteira do fornecedor: só o resumo.

create table public.verificacoes (
  id bigint generated always as identity primary key,
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  tipo text not null
    check (tipo in ('cpf_receita', 'cpf_selfie', 'documento_selfie', 'antecedentes')),
  situacao text not null
    check (situacao in ('aprovado', 'recusado_corrigivel', 'duvida', 'recusado', 'erro')),
  resultado jsonb not null default '{}'::jsonb,  -- resumo (ex.: outcome_code)
  sessao_didit text,                             -- id da consulta no Didit
  custo_centavos_usd integer not null default 0, -- 0 quando não cobra
  criada_em timestamptz not null default now()
);
create index verificacoes_pessoa on public.verificacoes (pessoa_id, tipo, criada_em desc);

alter table public.verificacoes enable row level security;
-- Só leitura, só as próprias, nunca antecedentes. Gravar: só o servidor
-- (service_role ignora a RLS).
create policy "vê as próprias, sem antecedentes" on public.verificacoes
  for select to authenticated
  using (pessoa_id = private.minha_pessoa() and tipo <> 'antecedentes');
revoke all on public.verificacoes from anon, authenticated;
grant select on public.verificacoes to authenticated;
grant select, insert on public.verificacoes to service_role;

-- Preços (centavos de dólar, RN-247) e limites. Antecedentes desligados até
-- o advogado responder (RN-358, #204).
insert into public.configuracoes (chave, valor, sobre) values
  ('verif_preco_cpf_receita', 20, 'RN-357: consulta do CPF na Receita (centavos de US$)'),
  ('verif_preco_cpf_selfie', 20, 'RN-357: selfie comparada com a base oficial (centavos de US$)'),
  ('verif_preco_documento_selfie', 33, 'RN-357: plano B, documento + selfie (centavos de US$)'),
  ('verif_preco_antecedentes', 20, 'RN-358: certidão da Polícia Federal (centavos de US$)'),
  ('verif_limite_dia', 5, 'RN-350: consultas pagas por pessoa por dia, somando os tipos'),
  ('verif_antecedentes_ligado', 0, 'RN-358: 1 liga a consulta de antecedentes (só depois do advogado)')
on conflict (chave) do nothing;

-- Chamada pela função com o login da pessoa: diz quem é, se já foi aprovada
-- nesse tipo (cada pessoa é conferida uma vez, RN-357) e se passou do limite.
create function public.verificacao_preparar(p_tipo text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  eu uuid := private.minha_pessoa();
  hoje integer;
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
  return jsonb_build_object(
    'pessoa_id', eu,
    'ja_aprovado', exists (select 1 from public.verificacoes
                            where pessoa_id = eu and tipo = p_tipo
                              and situacao = 'aprovado'),
    'limite_atingido', hoje >= private.config('verif_limite_dia', 5),
    'preco', private.config('verif_preco_' || p_tipo, 0)
  );
end;
$$;
revoke all on function public.verificacao_preparar(text) from public, anon;
grant execute on function public.verificacao_preparar(text) to authenticated;
