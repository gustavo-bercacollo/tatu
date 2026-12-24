"""A sandbox (docs/time-e-pipeline.md, seção 2): o Tatu de mentira dos robôs.

    py tool/sandbox.py migrar   aplica as migrações e o preparo da sandbox
    py tool/sandbox.py zerar    apaga tudo e recria as duas contas inventadas
    py tool/sandbox.py defines  escreve sandbox.env, para montar o app da sandbox
    py tool/sandbox.py token    cria a senha da rodada, para ler o código

Roda no GitHub (.github/workflows/sandbox.yml). A senha do banco vem do
segredo SANDBOX_DB_SENHA; nunca escrever aqui.

TRAVA: antes de qualquer coisa, confere o número do projeto. Só o que está em
supabase/sandbox/projeto.json passa, e o servidor de hoje nunca passa. O banco
confere de novo (private.exigir_sandbox e private.sandbox_zerar).
"""

import hashlib
import hmac
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote

RAIZ = Path(__file__).resolve().parent.parent
SERVIDOR_DE_HOJE = "qtnbnzkitctrywskjlcj"


class Recusado(Exception):
    pass


def carregar():
    texto = (RAIZ / "supabase/sandbox/projeto.json").read_text(encoding="utf-8")
    return json.loads(texto)


def conferir(projeto, sandbox):
    """Devolve o projeto só se ele for a sandbox; senão, recusa."""
    if projeto == SERVIDOR_DE_HOJE or sandbox == SERVIDOR_DE_HOJE:
        raise Recusado("Este é o servidor de hoje. Nada foi feito.")
    if not re.fullmatch(r"[a-z]{20}", projeto or ""):
        raise Recusado("Número de projeto inválido. Nada foi feito.")
    if projeto != sandbox:
        raise Recusado(f"{projeto} não é a sandbox. Nada foi feito.")
    return projeto


def rodar(comando, **extra):
    return subprocess.run(comando, check=True, cwd=RAIZ, **extra)


def psql(dados, *argumentos):
    # O pooler do Supabase escolhe o projeto pelo nome do usuário: com o
    # número conferido aqui, não dá para cair em outro banco.
    ambiente = {
        **os.environ,
        "PGHOST": dados["banco"],
        "PGPORT": "5432",
        "PGUSER": f"postgres.{dados['projeto']}",
        "PGPASSWORD": os.environ["SANDBOX_DB_SENHA"],
        "PGDATABASE": "postgres",
        "PGSSLMODE": "require",
    }
    rodar(["psql", "-X", "-q", "-v", "ON_ERROR_STOP=1", *argumentos], env=ambiente)


def migrar(dados):
    senha = quote(os.environ["SANDBOX_DB_SENHA"], safe="")
    url = (
        f"postgresql://postgres.{dados['projeto']}:{senha}"
        f"@{dados['banco']}:5432/postgres"
    )
    rodar(["supabase", "db", "push", "--include-all", "--yes", "--db-url", url])
    psql(dados, "-v", f"projeto={dados['projeto']}", "-f", "supabase/sandbox/preparar.sql")


def zerar(dados):
    psql(dados, "-c", f"select private.sandbox_zerar('{dados['projeto']}')")


def token(dados):
    # Os dois celulares rodam em máquinas separadas e chegam à mesma senha
    # sem passar uma para a outra.
    rodada = f"{os.environ['GITHUB_RUN_ID']}-{os.environ['GITHUB_RUN_ATTEMPT']}"
    novo = hmac.new(
        os.environ["SANDBOX_DB_SENHA"].encode(), rodada.encode(), hashlib.sha256
    ).hexdigest()[:48]
    print(f"::add-mask::{novo}", flush=True)
    psql(
        dados,
        "-c",
        "update private.sandbox set token_vale_ate = now() + interval '2 hours', "
        f"token_hash = sha256(convert_to('{novo}', 'UTF8'))",
    )
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as f:
        f.write(f"SANDBOX_TOKEN={novo}\n")


def defines(dados):
    # O app da sandbox: só o endereço dela, sem mapa nem Firebase.
    (RAIZ / "sandbox.env").write_text(
        f"SUPABASE_URL=https://{dados['projeto']}.supabase.co\n"
        f"SUPABASE_CHAVE={dados['chave_publica']}\n",
        encoding="utf-8",
    )


def duas_horas(dados):
    psql(dados, "-f", "supabase/sandbox/duas_horas.sql")


ACOES = {"duas-horas": duas_horas, "defines": defines, "migrar": migrar, "zerar": zerar, "token": token}


def main(argumentos):
    if len(argumentos) != 1 or argumentos[0] not in ACOES:
        print(__doc__)
        return 2
    dados = carregar()
    try:
        # SANDBOX_PROJETO deixa apontar para outro projeto só para a trava
        # recusar; sem ele, vale o do arquivo.
        conferir(os.environ.get("SANDBOX_PROJETO") or dados["projeto"], dados["projeto"])
    except Recusado as e:
        print(f"RECUSADO: {e}")
        return 1
    ACOES[argumentos[0]](dados)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
