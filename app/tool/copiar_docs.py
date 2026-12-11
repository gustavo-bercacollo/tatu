"""Copia de docs/ para app/assets/docs/ os textos que o app lê.

A fonte única continua sendo docs/ (RN-150). A cópia existe porque o
Android não empacota arquivos de fora da pasta app/ (com `../docs/` o
catálogo, os Termos e a Política ficavam vazios no APK).

Rodar depois de mudar qualquer um destes arquivos em docs/:
    py tool/copiar_docs.py
O teste test/docs_iguais_test.dart falha enquanto a cópia estiver velha.
"""

import pathlib
import shutil

ARQUIVOS = [
    "termos-de-uso.md",
    "politica-de-privacidade.md",
    "profissoes-reguladas.md",
    "catalogo-de-servicos.md",
]

app = pathlib.Path(__file__).resolve().parent.parent
origem = app.parent / "docs"
destino = app / "assets" / "docs"
destino.mkdir(parents=True, exist_ok=True)
for nome in ARQUIVOS:
    shutil.copyfile(origem / nome, destino / nome)
    print(f"copiado {nome}")
