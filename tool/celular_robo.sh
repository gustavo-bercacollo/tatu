#!/usr/bin/env bash
# Roda o roteiro (ROTEIRO, de app/maestro/) num celular virtual já ligado (.github/workflows/celulares.yml).
# As fotos, o vídeo e o registro ficam em resultado/.
set -uo pipefail
mkdir -p resultado && cd resultado
python3 ../tool/sandbox.py defines
. ../sandbox.env
export MAESTRO_CLI_NO_ANALYTICS=1 MAESTRO_DRIVER_STARTUP_TIMEOUT=180000
# O tempo máximo existe porque, se o celular virtual cai, o Maestro espera
# para sempre.
tempo() { perl -e 'alarm shift; exec @ARGV' "$@"; }
tempo ${LIMITE:-600} ~/.maestro/bin/maestro test "../app/maestro/${ROTEIRO:-entrar}.yaml" --debug-output debug \
  -e SANDBOX_URL="$SUPABASE_URL" -e SANDBOX_CHAVE="$SUPABASE_CHAVE" \
  -e SANDBOX_TOKEN="$SANDBOX_TOKEN"
saida=$?
# Por que parou; se o celular virtual caiu, a madrugada tenta de novo.
if [ $saida -ne 0 ]; then
  vivo=vivo
  if [ "${CELULAR:-}" = android ]; then
    [ "$(tempo 20 adb shell echo oi | tr -d '\r')" = oi ] || vivo=caiu
  fi
  python3 ../tool/robos.py motivo $vivo
fi
if [ "${CELULAR:-}" = android ]; then
  tempo 20 adb logcat -d > android.log
  tempo 20 adb logcat -b crash -d > android-quedas.log
fi
if [ "${CELULAR:-}" = iphone ]; then
  tempo 60 xcrun simctl spawn booted log show --last 6m --style compact \
    --predicate 'process == "Runner"' | grep -iE 'flutter|34018|keychain|error' | tail -400 > iphone.log
fi
# Fotos e vídeo saem da pasta escondida do Maestro.
find debug \( -name '*.png' -o -name '*.mp4' \) -exec cp {} . \;
# O registro do Maestro repete as variáveis: a senha da rodada não sai daqui.
python3 - <<'PY'
import os
from pathlib import Path
senha = os.environ["SANDBOX_TOKEN"].encode()
for f in Path(".").rglob("*"):
    if f.is_file() and senha in (dados := f.read_bytes()):
        f.write_bytes(dados.replace(senha, b"***"))
PY
exit $saida
