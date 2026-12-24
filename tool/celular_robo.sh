#!/usr/bin/env bash
# Roda o roteiro num celular virtual já ligado (.github/workflows/celulares.yml).
# As fotos, o vídeo e o registro ficam em resultado/.
set -uo pipefail
mkdir -p resultado && cd resultado
python3 ../tool/sandbox.py defines
. ../sandbox.env
export MAESTRO_CLI_NO_ANALYTICS=1 MAESTRO_DRIVER_STARTUP_TIMEOUT=180000
# O tempo máximo existe porque, se o celular virtual cai, o Maestro espera
# para sempre.
tempo() { perl -e 'alarm shift; exec @ARGV' "$@"; }
tempo 600 ~/.maestro/bin/maestro test ../app/maestro/entrar.yaml --debug-output debug \
  -e SANDBOX_URL="$SUPABASE_URL" -e SANDBOX_CHAVE="$SUPABASE_CHAVE" \
  -e SANDBOX_TOKEN="$SANDBOX_TOKEN"
saida=$?
if [ "${CELULAR:-}" = android ]; then
  tempo 20 adb logcat -d > android.log
  tempo 20 adb logcat -b crash -d > android-quedas.log
fi
# Fotos e vídeo saem da pasta escondida do Maestro.
find debug \( -name '*.png' -o -name '*.mp4' \) -exec cp {} . \;
# O registro do Maestro repete as variáveis: a senha da rodada não sai daqui.
grep -rlF "$SANDBOX_TOKEN" . 2>/dev/null | xargs -r sed -i.bak "s/$SANDBOX_TOKEN/***/g"
find . -name '*.bak' -delete
exit $saida
