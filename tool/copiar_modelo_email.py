"""Copia docs/email/codigo-de-acesso.html para a Edge Function enviar-email.

A função não lê arquivos do repositório: o modelo vai dentro dela como texto.
Rodar na raiz do projeto depois de mudar o modelo: py tool/copiar_modelo_email.py
"""
import json
from pathlib import Path

raiz = Path(__file__).resolve().parent.parent
html = (raiz / "docs/email/codigo-de-acesso.html").read_text(encoding="utf-8")
(raiz / "supabase/functions/enviar-email/modelo.ts").write_text(
    "// Gerado de docs/email/codigo-de-acesso.html (fonte única do modelo).\n"
    "// Depois de mudar o modelo, gere de novo: py tool/copiar_modelo_email.py (na raiz).\n"
    "export const modeloCodigo = " + json.dumps(html, ensure_ascii=False) + ";\n",
    encoding="utf-8", newline="\n")
print("modelo copiado")
