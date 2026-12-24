#!/usr/bin/env bash
# Testa o preparo e a trava num banco local recém-criado (GitHub Actions,
# .github/workflows/banco.yml). Nunca apontar para um projeto de verdade.
set -euo pipefail
cd "$(dirname "$0")"
export PGHOST=127.0.0.1 PGPORT=54322 PGUSER=postgres PGPASSWORD=postgres PGDATABASE=postgres
P=abcdefghijklmnopqrst
q() { psql -X -qAt -v ON_ERROR_STOP=1 -c "$1"; }
recusa() { # descrição, trecho esperado do erro, comando...
  local nome="$1" erro="$2" saida; shift 2
  if saida=$("$@" 2>&1); then echo "FALHOU: aceitou: $nome"; exit 1; fi
  grep -q "$erro" <<<"$saida" || { echo "FALHOU: $nome: $saida"; exit 1; }
  echo "ok: recusou $nome"
}
igual() { [ "$2" = "$3" ] || { echo "FALHOU: $1: veio '$2', esperado '$3'"; exit 1; }; echo "ok: $1"; }
preparar() { psql -X -q -v projeto=$P -f preparar.sql >/dev/null; }

igual "banco do zero não chama ninguém" "$(q 'select endereco from private.servidor')" ""

# Com cara de servidor de verdade: não prepara, e nada da sandbox fica lá.
q "update private.servidor set endereco = 'https://exemplo.invalid'"
recusa "preparar onde há endereço" nao_e_sandbox preparar
q "update private.servidor set endereco = ''"
q "insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000aa', 'gente@exemplo.com')"
recusa "preparar onde há gente" nao_e_sandbox preparar
igual "nenhuma função da sandbox ficou" \
  "$(q "select count(*) from pg_proc where proname like 'sandbox%'")" 0
q "delete from public.acessos; delete from public.pessoas; delete from auth.users"

preparar; preparar
recusa "zerar com outro número" nao_e_sandbox q "select private.sandbox_zerar('tsrqponmlkjihgfedcba')"
recusa "zerar sem número" nao_e_sandbox q "select private.sandbox_zerar(null)"
q "select private.sandbox_zerar('$P')"
q "insert into private.limites_uso (acao, chave) values ('x', 'y')"
q "select private.sandbox_zerar('$P')"
igual "zerar limpa e recria as duas contas" "$(q "select (select count(*) from auth.users) || ' ' ||
  (select count(*) from public.pessoas) || ' ' || (select count(*) from private.limites_uso) || ' ' ||
  (select count(*) from public.time_tatu)")" "2 2 0 0"
igual "profissional aprovado" "$(q "select f.verificacao || ' ' || x.situacao from public.profissionais f
  join public.profissoes_do_profissional x on x.profissional_id = f.pessoa_id")" "aprovada liberada"
igual "os números das regras continuam" "$(q "select count(*) > 10 from public.configuracoes")" t

# O código de entrada.
# (só o supabase_admin local troca para o usuário do Auth)
gancho() { PGUSER=supabase_admin psql -X -qAt -v ON_ERROR_STOP=1 -c "set role supabase_auth_admin" -c \
  "select public.sandbox_guardar_codigo('{\"user\":{\"email\":\"cliente@robo.invalid\"},\"email_data\":{\"token\":\"123456\"}}')"; }
gancho
q "update private.sandbox set token_hash = sha256('senha'), token_vale_ate = now() + interval '1 hour'"
ler() { psql -X -qAt -v ON_ERROR_STOP=1 -c "set role anon" -c "select public.sandbox_codigo('cliente@robo.invalid', '$1')"; }
igual "o teste lê o código" "$(ler senha)" 123456
recusa "ler o código com a senha errada" token_invalido ler outra
recusa "o app usar o gancho" "permission denied" psql -X -qAt -v ON_ERROR_STOP=1 -c "set role anon" \
  -c "select public.sandbox_guardar_codigo('{}')"
q "update private.sandbox set token_vale_ate = now() - interval '1 minute'"
recusa "ler com a senha vencida" token_invalido ler senha
q "update private.sandbox set token_vale_ate = now() + interval '1 hour'"

# O recado entre os robôs e a conta pronta para chamar.
falar() { psql -X -qAt -v ON_ERROR_STOP=1 -c "set role anon" -c "$1"; }
falar "select public.sandbox_dizer('codigo', '4321', 'senha')" >/dev/null
igual "o recado chega" "$(falar "select public.sandbox_ouvir('codigo', 'senha')")" 4321
recusa "dizer com a senha errada" token_invalido falar "select public.sandbox_dizer('codigo', '1', 'outra')"
recusa "ouvir com a senha errada" token_invalido falar "select public.sandbox_ouvir('codigo', 'outra')"
igual "cliente com endereço e CPF conferido" "$(q "select (select count(*) from public.enderecos_em_uso) || ' ' ||
  (select count(*) from public.verificacoes where situacao = 'aprovado')")" "1 1"
q "select private.sandbox_zerar('$P')"
igual "zerar apaga os recados" "$(q 'select count(*) from private.sandbox_recados')" 0

# Mesmo já preparada, se virar servidor de verdade, tudo se recusa.
q "insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000aa', 'gente@exemplo.com')"
recusa "zerar com gente dentro" nao_e_sandbox q "select private.sandbox_zerar('$P')"
recusa "guardar código com gente dentro" nao_e_sandbox gancho
recusa "ler código com gente dentro" nao_e_sandbox ler senha
igual "nada foi apagado" "$(q 'select count(*) from auth.users')" 3
echo "RESULTADO: tudo certo"
