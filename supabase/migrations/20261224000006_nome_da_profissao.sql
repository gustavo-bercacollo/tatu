-- #402 (RN-161): pedido e profissional se encontram pelo nome igual da
-- profissão, e o app gravava o nome curto do botão ("Limpeza" em vez de
-- "Diarista"). O nome guardado passa a ser sempre o do catálogo. Vale também
-- para quem está com o app antigo: o servidor corrige o nome na entrada.

create function private.nome_do_catalogo(p text) returns text
language sql immutable set search_path = '' as $$
  select case trim(p)
    when 'Limpeza' then 'Diarista'
    when 'Jardinagem' then 'Jardineiro'
    when 'Ar-condicionado' then 'Instalador de ar-condicionado'
    when 'Montador' then 'Montador de móveis'
    when 'Designer' then 'Designer gráfico'
    when 'Professor' then 'Professor particular'
    when 'Redator' then 'Redator e revisor'
    else p end
$$;
revoke execute on function private.nome_do_catalogo(text) from public;

-- A lista que o app manda, com os nomes certos. Dois nomes da mesma
-- profissão viram um: vale o primeiro, com as especialidades juntas (até 3,
-- RN-07) e os dois modos, se forem diferentes.
create function private.profissoes_do_catalogo(p jsonb) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  saida jsonb := '[]';
  e jsonb;
  antes jsonb;
  nome text;
  k int;
begin
  if p is null or jsonb_typeof(p) <> 'array' then return p; end if;
  for e in select value from jsonb_array_elements(p) loop
    nome := private.nome_do_catalogo(e ->> 'profissao');
    e := e || jsonb_build_object('profissao', nome);
    select ordinality::int - 1, value into k, antes
      from jsonb_array_elements(saida) with ordinality
      where value ->> 'profissao' = nome;
    if not found then
      saida := saida || jsonb_build_array(e);
      continue;
    end if;
    antes := antes || jsonb_build_object(
      'especialidades', to_jsonb(private.juntar_especialidades(
        array(select jsonb_array_elements_text(coalesce(nullif(antes -> 'especialidades', 'null'), '[]'))),
        array(select jsonb_array_elements_text(coalesce(nullif(e -> 'especialidades', 'null'), '[]'))))),
      'modo', case when coalesce(antes ->> 'modo', 'local') = coalesce(e ->> 'modo', 'local')
                   then coalesce(antes ->> 'modo', 'local') else 'ambos' end);
    saida := jsonb_set(saida, array[k::text], antes);
  end loop;
  return saida;
end $$;

create function private.juntar_especialidades(a text[], b text[]) returns text[]
language sql immutable set search_path = '' as $$
  select coalesce(array_agg(x order by n), '{}') from (
    select x, min(n) as n from unnest(a || b) with ordinality u(x, n)
    group by x order by min(n) limit 3) t
$$;
revoke execute on function private.profissoes_do_catalogo(jsonb),
  private.juntar_especialidades(text[], text[]) from public;

-- 1. O que já está guardado. Sem os gatilhos: mudar o nome não é novidade
-- para avisar ninguém nem motivo para nova análise.
alter table public.profissoes_do_profissional disable trigger user;
alter table public.pedidos disable trigger user;
alter table public.planos_fixos disable trigger user;

-- Quem tem os dois nomes fica com um só.
update public.profissoes_do_profissional certo set
  especialidades = private.juntar_especialidades(certo.especialidades, curto.especialidades),
  modo = case when certo.modo = curto.modo then certo.modo else 'ambos' end,
  ativa = certo.ativa or curto.ativa,
  ordem = least(certo.ordem, curto.ordem)
from public.profissoes_do_profissional curto
where curto.profissional_id = certo.profissional_id
  and curto.profissao <> certo.profissao
  and private.nome_do_catalogo(curto.profissao) = certo.profissao;
delete from public.profissoes_do_profissional curto
  using public.profissoes_do_profissional certo
  where curto.profissional_id = certo.profissional_id
    and curto.profissao <> certo.profissao
    and private.nome_do_catalogo(curto.profissao) = certo.profissao;

update public.profissoes_do_profissional
  set profissao = private.nome_do_catalogo(profissao)
  where profissao <> private.nome_do_catalogo(profissao);
update public.pedidos set profissao = private.nome_do_catalogo(profissao)
  where profissao <> private.nome_do_catalogo(profissao);
update public.planos_fixos set profissao = private.nome_do_catalogo(profissao)
  where profissao <> private.nome_do_catalogo(profissao);
update private.ia_respostas
  set profissoes = array(select private.nome_do_catalogo(x)
                         from unnest(profissoes) with ordinality u(x, n) order by n);
delete from private.cache_respostas;

alter table public.profissoes_do_profissional enable trigger user;
alter table public.pedidos enable trigger user;
alter table public.planos_fixos enable trigger user;

-- 2. Daqui para a frente, nada entra com o nome curto.
create function private.gravar_nome_do_catalogo() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.profissao := private.nome_do_catalogo(new.profissao);
  return new;
end $$;
revoke execute on function private.gravar_nome_do_catalogo() from public;
create trigger a_nome_do_catalogo before insert or update of profissao
  on public.profissoes_do_profissional
  for each row execute function private.gravar_nome_do_catalogo();
create trigger a_nome_do_catalogo before insert or update of profissao
  on public.pedidos
  for each row execute function private.gravar_nome_do_catalogo();
create trigger a_nome_do_catalogo before insert or update of profissao
  on public.planos_fixos
  for each row execute function private.gravar_nome_do_catalogo();

-- 3. Antes de comparar com o que a pessoa já tem: senão, o app antigo
-- salvando o perfil pareceria trocar de profissão (RN-359).
do $$
declare
  f text;
  def text;
  antigo text := E'    raise exception ''sem_conta'';\n  end if;\n';
begin
  foreach f in array array[
    'public.salvar_cadastro_profissional(text, text, jsonb)',
    'public.salvar_perfil_profissional(text, text, text, integer, jsonb)'
  ] loop
    def := replace(pg_get_functiondef(f::regprocedure), E'\r\n', E'\n');
    if (length(def) - length(replace(def, antigo, ''))) / length(antigo) <> 1 then
      raise exception 'trecho antigo não encontrado uma vez só em %', f;
    end if;
    execute replace(def, antigo, antigo
      || E'  p_profissoes := private.profissoes_do_catalogo(p_profissoes);\n');
  end loop;
end $$;

-- RN-11: "Receber chamados de".
create or replace function public.receber_chamados_de(p_desligadas text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  desligadas text[] := array(select private.nome_do_catalogo(x) from unnest(p_desligadas) x);
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if not exists (select 1 from public.profissoes_do_profissional
                 where profissional_id = eu
                   and profissao <> all (desligadas)) then
    raise exception 'profissoes_invalidas';
  end if;
  update public.profissoes_do_profissional
    set ativa = profissao <> all (desligadas)
    where profissional_id = eu;
end $$;

-- "À distância": a busca por uma profissão.
do $$
declare
  def text := pg_get_functiondef('public.a_distancia_agora(text)'::regprocedure);
  novo text;
begin
  novo := replace(replace(def,
    'coalesce(p_profissao, '''')', 'coalesce(private.nome_do_catalogo(p_profissao), '''')'),
    'a_distancia_calculo(p_profissao)', 'a_distancia_calculo(private.nome_do_catalogo(p_profissao))');
  if length(novo) - length(def) <> 2 * length('private.nome_do_catalogo()') then
    raise exception 'a_distancia_agora mudou: conferir';
  end if;
  execute novo;
end $$;
