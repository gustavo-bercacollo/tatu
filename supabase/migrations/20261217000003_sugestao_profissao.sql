-- 17/12/2026 (#233, RN-162): "Não achei a minha · Sugerir uma profissão"
-- chega ao Painel do time. O time aprova (entra no catálogo na próxima
-- versão do app) ou recusa com motivo; o profissional é avisado.

create table public.sugestoes_profissao (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  nome text not null check (char_length(nome) between 3 and 60),
  situacao text not null default 'em_analise'
    check (situacao in ('em_analise', 'aprovada', 'recusada')),
  motivo text,
  decidida_por text,
  decidida_em timestamptz,
  criada_em timestamptz not null default now(),
  unique (pessoa_id, nome)
);
alter table public.sugestoes_profissao enable row level security;
revoke all on public.sugestoes_profissao from anon, authenticated;

insert into public.configuracoes (chave, valor, sobre) values
  ('sugestoes_profissao_dia', 3, 'RN-162: profissões sugeridas por pessoa por dia')
on conflict (chave) do nothing;

-- App: sugere. Repetida pela mesma pessoa (sem diferença de maiúsculas):
-- devolve a que já existe.
create function public.sugerir_profissao(p_nome text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  n text := regexp_replace(trim(coalesce(p_nome, '')), '\s+', ' ', 'g');
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if char_length(n) not between 3 and 60 then raise exception 'dados_invalidos'; end if;
  if exists (select 1 from public.sugestoes_profissao
              where pessoa_id = eu and lower(nome) = lower(n)) then
    return;
  end if;
  perform private.checar_limite('sugestao_profissao', eu::text,
    private.config('sugestoes_profissao_dia', 3), 0, 'muitas_sugestoes');
  perform private.contar_uso('sugestao_profissao', eu::text);
  insert into public.sugestoes_profissao (pessoa_id, nome) values (eu, n);
end $$;

-- App: as minhas (para mostrar a situação).
create function public.minhas_sugestoes_profissao() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'nome', nome, 'situacao', situacao, 'motivo', motivo,
           'criada_em', criada_em) order by criada_em), '[]'::jsonb)
    from public.sugestoes_profissao where pessoa_id = private.minha_pessoa();
$$;

-- Painel: fila. p_aba: esperando ou decididas (30 dias). Junta as iguais
-- para o time ver quantos pediram a mesma.
create function public.painel_fila_sugestoes_profissao(p_aba text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select coalesce(jsonb_agg(x order by x.criada_em), '[]'::jsonb) from (
    select s.id, s.nome, s.situacao, s.motivo, s.criada_em,
           split_part(coalesce(p.nome, ''), ' ', 1) as quem,
           (select count(*) from public.sugestoes_profissao o
             where lower(o.nome) = lower(s.nome)) as pedidos,
           private.mais_um_dia_util(private.mais_um_dia_util(s.criada_em)) as prazo
      from public.sugestoes_profissao s join public.pessoas p on p.id = s.pessoa_id
     where case when p_aba = 'esperando' then s.situacao = 'em_analise'
                else s.situacao <> 'em_analise'
                     and s.decidida_em > now() - interval '30 days' end
     limit 300) x);
end $$;

-- Painel: aprovar ou recusar (com motivo). Decide junto todas as iguais
-- ainda em análise e avisa cada profissional.
create function public.painel_decidir_sugestao_profissao(
  p_id uuid, p_decisao text, p_motivo text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  n text;
  r record;
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  if p_decisao not in ('aprovada', 'recusada')
     or (p_decisao = 'recusada' and coalesce(trim(p_motivo), '') = '') then
    raise exception 'dados_invalidos';
  end if;
  select nome into n from public.sugestoes_profissao where id = p_id;
  if n is null then raise exception 'nao_encontrado'; end if;
  for r in update public.sugestoes_profissao
              set situacao = p_decisao,
                  motivo = case when p_decisao = 'recusada' then trim(p_motivo) end,
                  decidida_por = lower(coalesce(auth.jwt() ->> 'email', '')),
                  decidida_em = now()
            where lower(nome) = lower(n) and situacao = 'em_analise'
            returning pessoa_id, nome
  loop
    perform private.avisar(r.pessoa_id, 'profissional', 'sugestao_profissao',
      case when p_decisao = 'aprovada'
           then r.nome || ' foi aprovada'
           else 'Sobre a sua sugestão: ' || r.nome end,
      case when p_decisao = 'aprovada'
           then 'Ela entra no app na próxima atualização. Obrigado!'
           else trim(p_motivo) end,
      jsonb_build_object('tela', 'profissoes'));
  end loop;
end $$;

revoke execute on function public.sugerir_profissao(text),
  public.minhas_sugestoes_profissao(),
  public.painel_fila_sugestoes_profissao(text),
  public.painel_decidir_sugestao_profissao(uuid, text, text) from public, anon;
grant execute on function public.sugerir_profissao(text),
  public.minhas_sugestoes_profissao(),
  public.painel_fila_sugestoes_profissao(text),
  public.painel_decidir_sugestao_profissao(uuid, text, text) to authenticated;
