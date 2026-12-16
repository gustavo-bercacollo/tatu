-- 15/12/2026 (#175): busca do cliente em 4 etapas (2, 5, 10 e 20 km) e
-- região do profissional respeitada pelo servidor.
-- RN-19: as etapas ficam na configuração (raio_etapa_1_km a raio_etapa_4_km),
-- cada uma com raio_etapa_segundos. RN-356: o profissional escolhe uma das
-- etapas como região (padrão: a maior) e só recebe chamado, e só aparece em
-- "perto de você", até ela e até a etapa em que a busca está.
-- RN-250/RN-252: teto do deslocamento sobe para R$ 25 (configurável).

insert into public.configuracoes (chave, valor, sobre) values
  ('raio_etapa_1_km', 2, 'RN-19: 1ª etapa da busca (km)'),
  ('raio_etapa_2_km', 5, 'RN-19: 2ª etapa da busca (km)'),
  ('raio_etapa_3_km', 10, 'RN-19: 3ª etapa da busca (km)'),
  ('raio_etapa_4_km', 20, 'RN-19: 4ª etapa da busca (km); também o maior raio'),
  ('deslocamento_teto_centavos', 2500, 'RN-250: teto da taxa de deslocamento')
on conflict (chave) do update set valor = excluded.valor, sobre = excluded.sobre;
update public.configuracoes
  set sobre = 'RN-19: tempo de cada etapa da busca (segundos)'
  where chave = 'raio_etapa_segundos';

-- As etapas, da mais perto à mais longe (km). Sem configuração, as das regras.
create function private.raio_etapas() returns integer[]
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select array_agg(valor order by chave) from public.configuracoes
      where chave ~ '^raio_etapa_[0-9]+_km$' and valor > 0),
    array[2, 5, 10, 20])
$$;
revoke execute on function private.raio_etapas() from public;

-- RN-19: raio de agora (metros), conforme o tempo desde o pedido.
create or replace function private.raio_da_busca(criado timestamptz)
returns double precision
language sql stable set search_path = '' as $$
  select e[least(
           floor(extract(epoch from now() - criado)
                 / greatest(private.config('raio_etapa_segundos', 30), 1))::int + 1,
           array_length(e, 1))] * 1000.0
  from (select private.raio_etapas() as e) t
$$;

-- O maior raio (metros): "perto de você" e o limite de tudo.
create function private.raio_maximo() returns double precision
language sql stable security definer set search_path = '' as $$
  select (select max(x) from unnest(private.raio_etapas()) x) * 1000.0
$$;
revoke execute on function private.raio_maximo() from public;

-- RN-356: até onde um chamado chega a um profissional (metros): a etapa de
-- agora, a região dele e nunca além do maior raio.
create function private.alcance_m(criado timestamptz, regiao_km integer)
returns double precision
language sql stable security definer set search_path = '' as $$
  select least(private.raio_da_busca(criado), regiao_km * 1000.0,
               private.raio_maximo())
$$;
revoke execute on function private.alcance_m(timestamptz, integer) from public;

-- RN-356: escolha fora das opções vai para a opção imediatamente acima
-- (3 → 5 km; 15 → 20 km); acima da maior, a maior.
create function private.regiao_valida(km integer) returns integer
language sql stable security definer set search_path = '' as $$
  select coalesce((select min(x) from unnest(private.raio_etapas()) x where x >= km),
                  (select max(x) from unnest(private.raio_etapas()) x))
$$;
revoke execute on function private.regiao_valida(integer) from public;

alter table public.profissionais alter column raio_km set default 20;
-- 10 km era o padrão antigo do app, não uma escolha: vira o padrão novo
-- (a maior etapa). Decidido pelo Gustavo em 15/12/2026.
update public.profissionais set raio_km = private.raio_maximo()::int / 1000
  where raio_km = 10;
update public.profissionais set raio_km = private.regiao_valida(raio_km)
  where raio_km is distinct from private.regiao_valida(raio_km);

-- RN-250/RN-252: R$ 5 + R$ 1 por km, até o teto (R$ 25); visita maior que
-- zero e menor que a taxa vale a visita. Em centavos.
create or replace function private.taxa_deslocamento(km numeric, visita integer)
returns integer
language sql stable set search_path = '' as $$
  select case when coalesce(visita, 0) > 0 and visita < t then visita else t end
  from (select least(500 + 100 * round(km)::int,
                     private.config('deslocamento_teto_centavos', 2500)) as t) x
$$;

-- O app lê as etapas, o tempo de cada uma e o teto do deslocamento.
create or replace function public.configuracoes_publicas() returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(chave, valor), '{}'::jsonb)
  from public.configuracoes
  where chave in ('limite_mensagens_minuto', 'limite_arquivos_10min',
                  'limite_arquivos_chat', 'raio_etapa_segundos',
                  'deslocamento_teto_centavos')
     or chave ~ '^raio_etapa_[0-9]+_km$'
$$;

-- Troca os números antigos nas funções mais novas do banco (a definição vem
-- do próprio banco, como na 20261215000001):
-- * distribuir_agora: a etapa de agora vira o alcance (etapa e região);
-- * perto_de_mim_calculo: "perto" deixa de ser 3 km fixos;
-- * salvar_perfil_profissional: a região só aceita uma das etapas.
do $$
declare
  t record;
  def text;
  novo text;
begin
  for t in select * from (values
    ('private.distribuir_agora(uuid)',
     'private.raio_da_busca(d.criado_em)',
     'private.alcance_m(d.criado_em, f.raio_km)'),
    ('private.perto_de_mim_calculo(double precision, double precision)',
     'extensions.st_dwithin(f.posicao, ponto.g, 3000.0)',
     'extensions.st_dwithin(f.posicao, ponto.g, least(private.raio_maximo(), f.raio_km * 1000.0))'),
    ('public.salvar_perfil_profissional(text, text, text, integer, jsonb)',
     'p_raio_km not between 2 and 20',
     'p_raio_km <> all(private.raio_etapas())')
  ) v(f, antigo, troca) loop
    def := pg_get_functiondef(t.f::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho antigo não encontrado uma vez só em %', t.f;
    end if;
    novo := replace(def, t.antigo, t.troca);
    execute novo;
  end loop;
end $$;
