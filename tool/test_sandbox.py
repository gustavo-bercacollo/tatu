"""py -m unittest tool/test_sandbox.py: a trava do "zerar a sandbox"."""

import contextlib
import io
import os
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).parent))
import sandbox  # noqa: E402

CERTO = "abcdefghijklmnopqrst"
OUTRO = "tsrqponmlkjihgfedcba"


class Trava(unittest.TestCase):
    def tentar(self, acao, projeto, no_arquivo=CERTO):
        dados = {"projeto": no_arquivo, "banco": "banco.invalid"}
        ambiente = {"SANDBOX_DB_SENHA": "x", "SANDBOX_PROJETO": projeto}
        with (
            mock.patch.object(sandbox, "carregar", return_value=dados),
            mock.patch.object(sandbox.subprocess, "run") as rodou,
            mock.patch.dict(os.environ, ambiente),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            return sandbox.main([acao]), rodou

    def test_outro_projeto_e_recusado_sem_tocar_no_banco(self):
        for acao in sandbox.ACOES:
            for projeto in (OUTRO, sandbox.SERVIDOR_DE_HOJE, "x", CERTO + "'"):
                with self.subTest(acao=acao, projeto=projeto):
                    saida, rodou = self.tentar(acao, projeto)
                    self.assertEqual(saida, 1)
                    rodou.assert_not_called()

    def test_servidor_de_hoje_no_arquivo_tambem_e_recusado(self):
        hoje = sandbox.SERVIDOR_DE_HOJE
        for projeto in ("", hoje):
            saida, rodou = self.tentar("zerar", projeto, no_arquivo=hoje)
            self.assertEqual(saida, 1)
            rodou.assert_not_called()

    def test_sem_projeto_no_arquivo_e_recusado(self):
        saida, rodou = self.tentar("zerar", "", no_arquivo="")
        self.assertEqual(saida, 1)
        rodou.assert_not_called()

    def test_a_sandbox_passa_e_o_usuario_do_banco_leva_o_numero_dela(self):
        saida, rodou = self.tentar("zerar", "")
        self.assertEqual(saida, 0)
        rodou.assert_called_once()
        self.assertEqual(rodou.call_args.kwargs["env"]["PGUSER"], f"postgres.{CERTO}")


class SenhaDaRodada(unittest.TestCase):
    def senha(self, rodada):
        saida = io.StringIO()
        ambiente = {
            "SANDBOX_DB_SENHA": "x",
            "GITHUB_RUN_ID": rodada,
            "GITHUB_RUN_ATTEMPT": "1",
            "GITHUB_ENV": os.devnull,
        }
        with (
            mock.patch.object(sandbox, "psql"),
            mock.patch.dict(os.environ, ambiente),
            contextlib.redirect_stdout(saida),
        ):
            sandbox.token({})
        return saida.getvalue()

    def test_as_duas_maquinas_chegam_a_mesma_e_a_proxima_rodada_nao(self):
        self.assertEqual(self.senha("1"), self.senha("1"))
        self.assertNotEqual(self.senha("1"), self.senha("2"))


if __name__ == "__main__":
    unittest.main()
