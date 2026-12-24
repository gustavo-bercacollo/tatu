"""Robôs nos celulares virtuais (#399): por que pararam e o que fazer.

  motivo   no fim de cada celular: escreve resultado/motivo.txt
  decidir  no fim da rodada da madrugada: nada, tentar de novo ou um aviso

O celular virtual que cai não é falha do Tatu: tenta de novo uma vez. Aviso é
uma issue com a etiqueta `gustavo`, criada pelo robô do GitHub (o GitHub não
avisa a pessoa do que ela mesma fez). Mesmo motivo com issue aberta: só
atualiza o texto dela, que não manda aviso.
"""

import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

CAIU = "o celular virtual caiu"
LADOS = {"pedido-cliente": "Cliente", "pedido-profissional": "Profissional"}
DONO = "gustavo-bercacollo"


def ler_motivo(registro, vivo):
    """O motivo, pelo registro do Maestro e se o celular ainda responde."""
    if not vivo:
        return CAIU
    erros = re.findall(r"CommandFailed: (.+)", registro)
    if not erros:
        return "passou do tempo máximo sem dizer a tela"
    erro = erros[-1].strip()
    if m := re.match(r'Assertion is false: "(.+)" is visible', erro):
        return f"esperou “{m[1]}”, e não apareceu"
    if m := re.match(r"Element not found: Text matching regex: (.+)", erro):
        return f"não achou “{m[1]}” para tocar"
    if m := re.match(r'Error: O outro robô não mandou o recado "(.+)"', erro):
        return f"esperou o outro robô (recado “{m[1]}”)"
    return erro[:200]


def decidir(resultados, motivos, tentativa):
    """(ação, partes): "nada", "de_novo" ou "avisar"."""
    if resultados["apk"] != "success":
        return "avisar", ["Não deu para montar o app"]
    if resultados["zerar"] != "success":
        return "avisar", ["Não deu para zerar a sandbox"]
    if resultados["android"] == "success":
        return "nada", []
    # Sem motivo: o celular nem chegou a ligar.
    if any(m in (None, CAIU) for m in motivos.values()):
        if tentativa < 2:
            return "de_novo", []
        return "avisar", ["O celular virtual caiu duas vezes seguidas"]
    partes = [f"{LADOS[k]}: {m}" for k, m in motivos.items() if m]
    return "avisar", partes or ["O teste falhou depois do roteiro"]


def marca(partes):
    return "robo-" + hashlib.sha256("\n".join(partes).encode()).hexdigest()[:12]


def texto(partes, link):
    return "\n".join([
        f"@{DONO}, o teste da madrugada não chegou ao fim.",
        "",
        "**Onde parou**",
        *[f"- {p}" for p in partes],
        "",
        f"**Vídeos:** [rodada mais recente com esta falha]({link}), no fim da página, em *Artifacts*.",
        "",
        "Você não precisa fazer nada: mostre esta issue ao Claude. Se a falha se "
        "repetir pelo mesmo motivo, não chega outro aviso; só o link acima muda.",
        "",
        f"<!-- {marca(partes)} -->",
    ])


def gh(*args, entrada=None):
    return subprocess.run(["gh", *args], input=entrada, check=True, text=True,
                          encoding="utf-8", stdout=subprocess.PIPE).stdout


def avisar(partes, link, chamar=gh):
    abertas = json.loads(chamar("issue", "list", "--state", "open", "--label",
                                "gustavo", "--limit", "200", "--json", "number,body"))
    corpo = texto(partes, link)
    for i in abertas:
        if marca(partes) in i["body"]:
            chamar("issue", "edit", str(i["number"]), "--body-file", "-", entrada=corpo)
            return f"já avisado na issue {i['number']}"
    titulo = "Robôs da madrugada: " + partes[0]
    return chamar("issue", "create", "--title", titulo[:120], "--body-file", "-",
                  "--label", "gustavo", "--label", "bug", entrada=corpo)


def main():
    if sys.argv[1] == "motivo":
        registros = sorted(Path(".").rglob("maestro.log"), key=lambda f: len(f.parts))
        registro = registros[0].read_text("utf-8", "replace") if registros else ""
        motivo = ler_motivo(registro, sys.argv[2] == "vivo")
        Path("motivo.txt").write_text(motivo, "utf-8")
        print("Parou:", motivo)
        return
    pasta = Path(sys.argv[2])
    motivos = {}
    for k in LADOS:
        video = pasta / f"video-{k}"
        arquivo = video / "motivo.txt"
        if arquivo.exists():
            motivos[k] = arquivo.read_text("utf-8")
        elif not video.exists():
            motivos[k] = None
    resultados = {k: v["result"] for k, v in json.loads(os.environ["RESULTADOS"]).items()}
    tentativa = int(os.environ.get("TENTATIVA") or 1)
    acao, partes = decidir(resultados, motivos, tentativa)
    print(acao, partes)
    if acao == "de_novo":
        gh("workflow", "run", "celulares.yml", "--ref", os.environ["GITHUB_REF_NAME"],
           "-f", "teste=pedido", "-f", "avisar=true", "-f", "tentativa=2")
    if acao == "avisar":
        print(avisar(partes, os.environ["LINK"]))


if __name__ == "__main__":
    main()
