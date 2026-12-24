"""python3 -m unittest tool/test_robos.py: quando os robôs avisam o Gustavo."""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import robos  # noqa: E402

BOM = {"apk": "success", "zerar": "success", "android": "success"}
RUIM = BOM | {"android": "failure"}
C, P = "pedido-cliente", "pedido-profissional"


class Motivo(unittest.TestCase):
    def test_diz_a_tela(self):
        casos = {
            'x CommandFailed: Assertion is false: "Sim, confirmar" is visible\n':
                "esperou “Sim, confirmar”, e não apareceu",
            "x CommandFailed: Element not found: Text matching regex: Chamar encanador\n":
                "não achou “Chamar encanador” para tocar",
            'x CommandFailed: Error: O outro robô não mandou o recado "online".\n':
                "esperou o outro robô (recado “online”)",
            "": "passou do tempo máximo sem dizer a tela",
        }
        for registro, motivo in casos.items():
            self.assertEqual(robos.ler_motivo(registro, True), motivo)

    def test_celular_que_caiu_vale_mais_que_o_registro(self):
        self.assertEqual(robos.ler_motivo("CommandFailed: qualquer", False), robos.CAIU)


class Decisao(unittest.TestCase):
    def test_passou(self):
        self.assertEqual(robos.decidir(BOM, {}, 1), ("nada", []))

    def test_celular_caiu_tenta_de_novo_uma_vez(self):
        for motivos in ({C: robos.CAIU, P: "esperou"}, {C: None}):
            self.assertEqual(robos.decidir(RUIM, motivos, 1)[0], "de_novo")
            self.assertEqual(robos.decidir(RUIM, motivos, 2)[0], "avisar")

    def test_falha_do_tatu_avisa_na_hora(self):
        acao, partes = robos.decidir(RUIM, {C: "a", P: "b"}, 1)
        self.assertEqual((acao, partes), ("avisar", ["Cliente: a", "Profissional: b"]))

    def test_nem_montou(self):
        r = {"apk": "failure", "zerar": "skipped", "android": "skipped"}
        self.assertEqual(robos.decidir(r, {}, 1)[1], ["Não deu para montar o app"])


class Aviso(unittest.TestCase):
    def avisar(self, abertas, partes=("Cliente: a",)):
        feitos = []

        def gh(*args, entrada=None):
            feitos.append(args[1])
            return json.dumps(abertas) if args[1] == "list" else "ok"

        robos.avisar(list(partes), "https://link.invalid", chamar=gh)
        return feitos

    def test_motivo_novo_cria_um_aviso(self):
        outra = {"number": 1, "body": robos.texto(["Cliente: b"], "x")}
        self.assertEqual(self.avisar([outra]), ["list", "create"])

    def test_mesmo_motivo_nao_avisa_de_novo(self):
        mesma = {"number": 1, "body": robos.texto(["Cliente: a"], "link de ontem")}
        self.assertEqual(self.avisar([mesma]), ["list", "edit"])


if __name__ == "__main__":
    unittest.main()
