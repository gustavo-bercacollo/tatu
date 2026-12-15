-- Issue #176 (RN-157): profissão regulada só recebe chamado, e só aparece em
-- "perto de você" e "à distância", depois que o registro foi conferido
-- (situacao 'liberada'). Sem registro, em análise, não encontrado ou pausado:
-- fica de fora. As outras profissões dele e as profissões comuns seguem como
-- antes (só a pausada fica de fora).
--
-- O servidor passa a saber quais são as reguladas: a tabela abaixo é a lista
-- de docs/profissoes-reguladas.md (seção 1, aceitas no Tatu), com o nome já
-- normalizado do mesmo jeito que o app (`normalizarProfissao`: minúsculas,
-- sem acento, sem "(a)", sem o "a"/"o" final de cada palavra). O teste
-- `test/reguladas_no_servidor_test.dart` falha se esta lista e o documento
-- discordarem. Mudou o documento: atualizar esta lista numa migração nova.
create table public.profissoes_reguladas (
  nome text primary key,   -- normalizado
  conselho text not null
);
alter table public.profissoes_reguladas enable row level security;
-- Sem política: ninguém lê pelo app; só as funções do servidor.

insert into public.profissoes_reguladas (nome, conselho) values
  ('advogad', 'OAB'),
  ('contador', 'CRC'),
  ('engenheir', 'CREA'),
  ('arquitet e urbanist', 'CAU'),
  ('tecnic industrial', 'CRT'),
  ('tecnic agricol', 'CRTA'),
  ('psicolog', 'CRP'),
  ('nutricionist', 'CRN'),
  ('personal trainer', 'CREF'),
  ('profissional de educaca fisic', 'CREF'),
  ('fisioterapeut', 'CREFITO'),
  ('terapeut ocupacional', 'CREFITO'),
  ('fonoaudiolog', 'CRFa'),
  ('enfermeir', 'COREN'),
  ('tecnic', 'COREN'),
  ('auxiliar de enfermagem', 'COREN'),
  ('medic veterinari', 'CRMV'),
  ('biolog', 'CRBio'),
  ('quimic', 'CRQ'),
  ('administrador', 'CRA'),
  ('economist', 'CORECON'),
  ('assistente social', 'CRESS'),
  ('corretor de imoveis', 'CRECI'),
  ('corretor de seguros', 'SUSEP'),
  ('tradutor public', 'Junta Comercial'),
  ('gui de turism', 'Cadastur'),
  ('instrutor de transit', 'Detran'),
  ('frete e mudanc', 'CNH'),
  ('motorist particular', 'CNH');

-- Mesma conta do app (`normalizarProfissao`).
create function private.normalizar_profissao(t text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(
    regexp_replace(
      btrim(regexp_replace(
        translate(lower(replace(t, '(a)', '')),
                  'áàâãäéèêëíìîïóòôõöúùûüç', 'aaaaaeeeeiiiiooooouuuuc'),
        '\s+', ' ', 'g')),
      '(\w{3,})[ao](\s|$)', '\1\2', 'g'),
    '\s+$', '')
$$;
revoke execute on function private.normalizar_profissao(text) from public;

-- A profissão da pessoa recebe chamado e aparece nas listas?
create function private.profissao_recebe(x public.profissoes_do_profissional)
returns boolean
language sql stable security definer set search_path = '' as $$
  select case
    when exists (select 1 from public.profissoes_reguladas r
                 where r.nome = private.normalizar_profissao(x.profissao))
      then x.situacao = 'liberada'
    else x.situacao <> 'pausada'
  end
$$;
revoke execute on function private.profissao_recebe(public.profissoes_do_profissional)
  from public;

-- Troca o filtro antigo nas três funções que escolhem quem recebe ou aparece:
-- a distribuição dos chamados, "perto de mim" e "à distância agora" (as
-- versões `_calculo`, que as públicas chamam, desde os limites de uso). A
-- definição de cada uma vem do próprio banco (a versão mais nova), então
-- nada mais muda nelas.
do $$
declare
  f oid;
  def text;
  novo text;
begin
  foreach f in array array[
    'private.distribuir_agora(uuid)'::regprocedure::oid,
    'private.perto_de_mim_calculo(double precision, double precision)'::regprocedure::oid,
    'private.a_distancia_calculo(text)'::regprocedure::oid
  ] loop
    def := pg_get_functiondef(f);
    novo := replace(def, 'x.situacao <> ''pausada''',
                    'private.profissao_recebe(x)');
    if novo = def then
      raise exception 'filtro antigo não encontrado em %', f::regprocedure;
    end if;
    execute novo;
  end loop;
end $$;
