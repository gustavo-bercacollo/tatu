-- 17/12/2026 (#235): quando a IA do celular não sabe a profissão, o
-- servidor pergunta ao Claude Haiku (função identificar-profissao).
-- DESLIGADO até existir a chave da Anthropic (ia_haiku_ligada = 0).
-- Limites para não gastar à toa: 10 por pessoa por dia e 2.000 no Tatu
-- inteiro; texto igual usa a resposta guardada (não paga de novo).

create table private.ia_respostas (
  chave text primary key,              -- md5 do texto normalizado + modo
  profissoes text[] not null,
  criada_em timestamptz not null default now()
);
alter table private.ia_respostas enable row level security;

insert into public.configuracoes (chave, valor, sobre) values
  ('ia_haiku_ligada', 0, '#235: 1 = pergunta ao Haiku quando o celular não sabe a profissão'),
  ('ia_haiku_dia_pessoa', 10, '#235: perguntas ao Haiku por pessoa por dia'),
  ('ia_haiku_dia_total', 2000, '#235: perguntas ao Haiku no Tatu inteiro por dia')
on conflict (chave) do nothing;

-- Antes de perguntar: desligada, resposta guardada ou limite. Conta o uso
-- só quando vai mesmo perguntar.
create function public.ia_preparar(p_chave text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  guardada text[];
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if private.config('ia_haiku_ligada', 0) <> 1 then
    return jsonb_build_object('ligada', false);
  end if;
  select profissoes into guardada from private.ia_respostas where chave = p_chave;
  if guardada is not null then
    return jsonb_build_object('ligada', true, 'guardada', to_jsonb(guardada));
  end if;
  perform private.checar_limite('ia_haiku', eu::text,
    private.config('ia_haiku_dia_pessoa', 10), 0, 'muitas_perguntas_ia');
  perform private.checar_limite('ia_haiku_total', 'tatu',
    private.config('ia_haiku_dia_total', 2000), 0, 'muitas_perguntas_ia');
  perform private.contar_uso('ia_haiku', eu::text);
  perform private.contar_uso('ia_haiku_total', 'tatu');
  return jsonb_build_object('ligada', true);
end $$;
revoke execute on function public.ia_preparar(text) from public, anon;
grant execute on function public.ia_preparar(text) to authenticated;

-- Só a função do servidor guarda (ninguém do app envenena a memória).
create function public.ia_guardar(p_chave text, p_profissoes text[]) returns void
language sql security definer set search_path = '' as $$
  insert into private.ia_respostas (chave, profissoes) values (p_chave, p_profissoes)
  on conflict (chave) do nothing;
$$;
revoke execute on function public.ia_guardar(text, text[]) from public, anon, authenticated;
grant execute on function public.ia_guardar(text, text[]) to service_role;

-- Respostas guardadas há mais de 90 dias saem (o catálogo muda).
select cron.schedule('tatu-limpar-ia', '45 4 * * *',
  $$delete from private.ia_respostas where criada_em < now() - interval '90 days'$$);
