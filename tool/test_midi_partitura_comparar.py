"""Testes de tool/midi_partitura_comparar.py (passo 06 do plano 22).

Rodar com: cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura_comparar -v
(sem music21, o arquivo é pulado)
"""

import contextlib
import io
import os
import sqlite3
import tempfile
import unittest
from pathlib import Path

try:
    import music21  # noqa: F401
except ImportError:
    raise unittest.SkipTest("music21 ausente")

from music21 import meter, note, stream

import midi_partitura_comparar as c

# (altura MIDI, início em semínimas, duração em semínimas), contado do primeiro compasso 4/4.
NOTAS = [(60, 0, 1), (64, 1, 1), (67, 2, 2), (72, 4, 2), (48, 6, 2)]


def escrever(caminho, notas, compassos=2):
    """MusicXML de uma pauta com `compassos` compassos 4/4; cada nota cai dentro do seu compasso."""
    part = stream.Part()
    for i in range(compassos):
        m = stream.Measure(number=i + 1)
        if i == 0:
            m.insert(0, meter.TimeSignature("4/4"))
        for altura, inicio, dur in notas:
            if int(inicio // 4) == i:
                m.insert(inicio - 4 * i, note.Note(altura, quarterLength=dur))
        part.insert(4 * i, m)
    score = stream.Score()
    score.insert(0, part)
    score.write("musicxml", fp=caminho)
    return caminho


class CompararTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.pasta = tmp.name

    def arquivo(self, nome, notas, compassos=2):
        return escrever(os.path.join(self.pasta, nome + ".musicxml"), notas, compassos)

    def test_xmls_iguais_dao_um(self):
        r = c.comparar(self.arquivo("a", NOTAS), self.arquivo("b", NOTAS))
        self.assertEqual(r["notas_iguais"], 1.0)
        self.assertEqual(r["compassos_iguais"], 1.0)
        self.assertEqual(r["figuras_iguais"], 1.0)
        self.assertEqual(r["compassos_comparados"], 2)

    def test_nota_que_falta_da_menos_de_um(self):
        gerado = [n for n in NOTAS if n[0] != 72]
        r = c.comparar(self.arquivo("g", gerado), self.arquivo("r", NOTAS))
        self.assertLess(r["notas_iguais"], 1.0)
        self.assertAlmostEqual(r["notas_iguais"], 0.8)

    def test_nota_deslocada_uma_semimina_nao_conta(self):
        gerado = [(72, 5, 1) if n[0] == 72 else n for n in NOTAS]  # sem sobrepor a nota seguinte
        r = c.comparar(self.arquivo("g", gerado), self.arquivo("r", NOTAS))
        self.assertAlmostEqual(r["notas_iguais"], 0.8)
        self.assertEqual(r["compassos_iguais"], 0.5)

    def test_real_com_dois_compassos_a_mais_nao_derruba(self):
        real = NOTAS + [(60, 8, 1), (62, 12, 1)]
        r = c.comparar(self.arquivo("g", NOTAS), self.arquivo("r", real, compassos=4))
        self.assertEqual(r["compassos_comparados"], 2)
        self.assertEqual(r["notas_iguais"], 1.0)

    def test_figura_diferente_so_conta_em_figuras(self):
        gerado = [(67, 2, 1) if n[0] == 67 else n for n in NOTAS]
        r = c.comparar(self.arquivo("g", gerado), self.arquivo("r", NOTAS))
        self.assertEqual(r["notas_iguais"], 1.0)
        self.assertAlmostEqual(r["figuras_iguais"], 0.8)

    def test_ornamento_nao_entra_na_conta(self):
        gerado_path = self.arquivo("g", NOTAS)
        # apojatura (nota de adorno) em 0,5 semínima: ignorada dos dois lados
        from music21 import converter

        score = converter.parse(gerado_path)
        m1 = score.parts[0].getElementsByClass(stream.Measure)[0]
        m1.insert(0.5, note.Note(62).getGrace())
        score.write("musicxml", fp=gerado_path)
        r = c.comparar(gerado_path, self.arquivo("r", NOTAS))
        self.assertEqual(r["notas_iguais"], 1.0)

    def test_arquivo_faltando_da_erro_claro(self):
        faltando = os.path.join(self.pasta, "nao_existe.musicxml")
        with self.assertRaises(FileNotFoundError) as cm:
            c.comparar(faltando, self.arquivo("r", NOTAS))
        self.assertIn("nao_existe.musicxml", str(cm.exception))


class CliTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.pasta = Path(tmp.name)

    def test_cli_imprime_mediana_e_ignora_pares_provaveis(self):
        gerado, pdmx, mutopia = self.pasta / "gerado", self.pasta / "pdmx", self.pasta / "mutopia"
        for d in (gerado, pdmx, mutopia):
            d.mkdir()
        escrever(str(gerado / "obra_a.musicxml"), NOTAS)
        escrever(str(pdmx / "QmTeste.musicxml"), NOTAS)
        index = self.pasta / "index.sqlite"
        with sqlite3.connect(index) as con:
            con.execute("create table works (id integer primary key, hash text)")
            con.execute("insert into works values (1, 'QmTeste')")
            con.execute("insert into works values (2, 'QmTeste')")
        pares = self.pasta / "pares.csv"
        pares.write_text("arquivo,work_id,certeza\nobra_a,1,certa\nobra_a.mid,2,provavel\n", encoding="utf-8")
        with contextlib.redirect_stdout(io.StringIO()) as saida:
            codigo = c.main(["--pares", str(pares), "--gerado", str(gerado), "--real-pdmx", str(pdmx),
                             "--real-mutopia", str(mutopia), "--index", str(index)])
        self.assertEqual(codigo, 0)
        texto = saida.getvalue()
        self.assertIn("obra_a work=1", texto)
        self.assertNotIn("work=2", texto)
        self.assertIn("notas_iguais_mediana=1.0000 pares_medidos=1", texto)


if __name__ == "__main__":
    unittest.main()
