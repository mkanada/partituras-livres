import unittest

import pytest

pytest.importorskip("mido")

import avaliar as a  # noqa: E402


class PontuarTest(unittest.TestCase):
    def teste_gabarito_contra_ele_mesmo_da_1(self):
        g = [(i * 0.5, 0.5) for i in range(40)]
        r = a.pontuar(g, list(g), 4.0, 4.0, len(g))
        self.assertEqual(r["onset_f1"], 1.0)
        self.assertEqual(r["valor_acc"], 1.0)
        self.assertEqual(r["compasso"], 1)

    def teste_escala_e_deslocamento_sao_ajustados(self):
        g = [(i * 1.5, 1.5) for i in range(30)]
        p = [(i * 1.0 + 3, 1.0) for i in range(30)]  # batida pontuada = 1 unidade
        r = a.pontuar(g, p, 6.0, 4.0, len(p))
        self.assertEqual(r["onset_f1"], 1.0)
        self.assertEqual(r["escala"], 1.5)
        self.assertEqual(r["compasso"], 1)  # 4 unidades * 1.5 = 6 semínimas

    def teste_nota_perdida_e_errada_baixam_o_f1(self):
        g = [(i * 1.0, 1.0) for i in range(10)]
        p = [(i * 1.0, 1.0) for i in range(10)]
        p[0] = None
        p[1] = (1.4, 1.0)
        r = a.pontuar(g, p, 4.0, 4.0, 9)
        self.assertLess(r["onset_f1"], 1.0)
        self.assertAlmostEqual(r["onset_recall"], 0.8)

    def teste_na_batida_ignora_batida_pulada(self):
        g = [(i * 0.5, 0.5) for i in range(40)]
        p = [(x + (1 if i > 20 else 0), d) for i, (x, d) in enumerate(g)]  # pulou uma batida
        r = a.pontuar(g, p, 4.0, 4.0, 40)
        self.assertEqual(r["na_batida"], 1.0)
        self.assertLess(r["onset_f1"], 1.0)

    def teste_compasso_errado(self):
        g = [(i * 1.0, 1.0) for i in range(10)]
        r = a.pontuar(g, list(g), 3.0, 4.0, 10)
        self.assertEqual(r["compasso"], 0)


if __name__ == "__main__":
    unittest.main()
