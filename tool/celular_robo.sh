#!/usr/bin/env bash
# Roda o roteiro num celular virtual já ligado (.github/workflows/celulares.yml).
# As fotos, o vídeo e o registro ficam em resultado/.
set -uo pipefail
mkdir -p resultado && cd resultado
python3 ../tool/sandbox.py defines
. ../sandbox.env
export MAESTRO_CLI_NO_ANALYTICS=1 MAESTRO_DRIVER_STARTUP_TIMEOUT=180000
~/.maestro/bin/maestro test ../app/maestro/entrar.yaml --debug-output debug \
  -e SANDBOX_URL="$SUPABASE_URL" -e SANDBOX_CHAVE="$SUPABASE_CHAVE" \
  -e SANDBOX_TOKEN="$SANDBOX_TOKEN"
saida=$?
if command -v adb >/dev/null && [ "${CELULAR:-}" = android ]; then
  adb logcat -d > android.log
  adb logcat -b crash -d > android-quedas.log
fi
# O registro do Maestro repete as variáveis: a senha da rodada não sai daqui.
grep -rlF "$SANDBOX_TOKEN" . 2>/dev/null | xargs -r sed -i.bak "s/$SANDBOX_TOKEN/***/g"
find . -name '*.bak' -delete
exit $saida
