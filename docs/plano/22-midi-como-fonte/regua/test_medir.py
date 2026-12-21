"""Testes de aceitação da régua (um por item da seção Régua do 00-objetivo.md).

Rodar, na raiz do projeto:
  dist/piloto-midi/venv/bin/python -m unittest discover -s docs/plano/22-midi-como-fonte/regua -v
Não usa dados do projeto: MIDIs e XMLs são criados em pasta temporária, que some no fim.
"""
import contextlib
import io
import os
import sys
import tempfile
import unittest

import mido

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402


def musicxml(partes):
    """partes: lista de partes; cada parte, lista de compassos (XML de dentro de <measure>)."""
    lista = "".join(f'<score-part id="P{i + 1}"><part-name>Piano</part-name></score-part>'
                    for i in range(len(partes)))
    corpo = ""
    for i, compassos in enumerate(partes):
        ms = "".join(f'<measure number="{n + 1}">{c}</measure>' for n, c in enumerate(compassos))
        corpo += f'<part id="P{i + 1}">{ms}</part>'
    return ('<?xml version="1.0" encoding="UTF-8"?>\n<score-partwise version="3.1">'
            f"<part-list>{lista}</part-list>{corpo}</score-partwise>")


def atributos(fifths=0, clave="G", staves=1):
    return (f"<attributes><divisions>1</divisions><key><fifths>{fifths}</fifths></key>"
            "<time><beats>4</beats><beat-type>4</beat-type></time>"
            f"<staves>{staves}</staves><clef><sign>{clave}</sign><line>2</line></clef></attributes>")


def nota(passo, oitava, dur, voz=1, alter=None):
    alt = f"<alter>{alter}</alter>" if alter is not None else ""
    return (f"<note><pitch><step>{passo}</step>{alt}<octave>{oitava}</octave></pitch>"
            f"<duration>{dur}</duration><voice>{voz}</voice></note>")


def pausa(dur, voz=1):
    return f"<note><rest/><duration>{dur}</duration><voice>{voz}</voice></note>"


def midi(caminho, notas, armadura=None):
    """notas: [(altura, inicio_em_ticks, duracao_em_ticks)], ppq 480."""
    mid = mido.MidiFile(ticks_per_beat=480)
    faixa = mido.MidiTrack()
    mid.tracks.append(faixa)
    if armadura is not None:
        faixa.append(mido.MetaMessage("key_signature", key=armadura, time=0))
    eventos = []
    for altura, ini, dur in notas:
        eventos.append((ini, "on", altura))
        eventos.append((ini + dur, "off", altura))
    eventos.sort(key=lambda e: (e[0], e[1] == "on"))
    t = 0
    for tick, tipo, altura in eventos:
        if tipo == "on":
            faixa.append(mido.Message("note_on", note=altura, velocity=64, time=tick - t))
        else:
            faixa.append(mido.Message("note_off", note=altura, velocity=0, time=tick - t))
        t = tick
    faixa.append(mido.MetaMessage("end_of_track", time=0))
    mid.save(caminho)


class Regua(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = self._tmp.name

    def tearDown(self):
        self._tmp.cleanup()

    def arquivo(self, nome, texto):
        caminho = os.path.join(self.dir, nome)
        with open(caminho, "w", encoding="utf-8") as f:
            f.write(texto)
        return caminho

    def peca(self, xml, notas=((60, 0, 480),), armadura=None):
        """Escreve MIDI e XML da mesma peça e devolve o veredito de medir.avaliar_peca."""
        mid = os.path.join(self.dir, "p.mid")
        midi(mid, list(notas), armadura)
        return medir.avaliar_peca(("p", mid, self.arquivo("p.musicxml", xml)))

    def test_compassos_fechados(self):
        vazio = self.arquivo("vazio.musicxml", musicxml([[atributos()]]))
        com_pausa = self.arquivo("pausa.musicxml", musicxml([[atributos() + pausa(4)]]))
        self.assertFalse(medir.analisar_xml(vazio)["fechado"])
        self.assertTrue(medir.analisar_xml(com_pausa)["fechado"])

    def test_clave_ok(self):
        certo = musicxml([[atributos(clave="G") + nota("C", 5, 4)],
                          [atributos(clave="F", staves=1) + nota("C", 3, 4)]])
        self.assertTrue(self.peca(certo, notas=((72, 0, 480), (48, 0, 480)))["clave_ok"])
        direita_em_fa = musicxml([[atributos(clave="F") + nota("C", 5, 4)],
                                  [atributos(clave="F") + nota("C", 3, 4)]])
        self.assertFalse(self.peca(direita_em_fa, notas=((72, 0, 480), (48, 0, 480)))["clave_ok"])
        esquerda_em_sol = musicxml([[atributos(clave="G") + nota("C", 5, 4)],
                                    [atributos(clave="G") + nota("C", 3, 4)]])
        self.assertFalse(self.peca(esquerda_em_sol, notas=((72, 0, 480), (48, 0, 480)))["clave_ok"])

    def test_clave_ok_excecao_70(self):
        # mais de 70% das notas da direita abaixo de C3: fá é aceito (regra do passo 04)
        grave = musicxml([[atributos(clave="F") + nota("C", 2, 4)],
                          [atributos(clave="F") + nota("C", 3, 4)]])
        self.assertTrue(self.peca(grave, notas=((36, 0, 480), (48, 0, 480)))["clave_ok"])

    def test_armadura_igual_meta(self):
        xml_bemois = musicxml([[atributos(fifths=-3) + nota("C", 4, 4)]])
        xml_zero = musicxml([[atributos(fifths=0) + nota("C", 4, 4)]])
        self.assertTrue(self.peca(xml_bemois, armadura="Eb")["armadura_igual_meta"])
        self.assertFalse(self.peca(xml_zero, armadura="Eb")["armadura_igual_meta"])

    def test_vozes_max_2(self):
        duas = musicxml([[atributos() + nota("C", 4, 2, voz=1) + nota("E", 4, 2, voz=2)]])
        tres = musicxml([[atributos() + nota("C", 4, 4, voz=1) + nota("E", 4, 4, voz=2)
                          + nota("G", 4, 4, voz=3)]])
        self.assertTrue(self.peca(duas)["vozes_max_2"])
        self.assertFalse(self.peca(tres)["vozes_max_2"])

    def test_fidelidade(self):
        notas = ((60, 0, 480), (64, 480, 960))  # C4 de 1 semínima, E4 de 2 semínimas, compasso de 4
        completo = musicxml([[atributos() + nota("C", 4, 1) + nota("E", 4, 2) + pausa(1)]])
        sem_e = musicxml([[atributos() + nota("C", 4, 1) + pausa(2) + pausa(1)]])
        self.assertEqual(self.peca(completo, notas=notas)["fidelidade"], 1.0)
        self.assertLess(self.peca(sem_e, notas=notas)["fidelidade"], 1.0)

    def test_pares_notas_iguais(self):
        xml = os.path.join(self.dir, "igual.musicxml")
        with open(xml, "w", encoding="utf-8") as f:
            f.write(musicxml([[atributos() + nota("C", 4, 1) + nota("E", 4, 2) + pausa(1)]]))
        self.assertEqual(medir.notas_iguais(xml, xml), 1.0)

    def test_duas_rodadas_iguais(self):
        pasta_midi = os.path.join(self.dir, "midis")
        pasta_xml = os.path.join(self.dir, "xml")
        os.makedirs(pasta_midi)
        os.makedirs(pasta_xml)
        for nome, altura in (("a", 60), ("b", 64)):
            midi(os.path.join(pasta_midi, f"{nome}.mid"), [(altura, 0, 480)])
            with open(os.path.join(pasta_xml, f"{nome}.musicxml"), "w", encoding="utf-8") as f:
                f.write(musicxml([[atributos() + nota("C", 4, 1)]]))
        saidas = []
        for _ in range(2):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                codigo = medir.main(["--xml", pasta_xml, "--midis", pasta_midi, "--processos", "1",
                                     "--pares", os.path.join(self.dir, "sem.csv")])
            self.assertEqual(codigo, 0)
            saidas.append(buf.getvalue())
        self.assertEqual(saidas[0], saidas[1])
        self.assertIn("convertidas=2", saidas[0])


if __name__ == "__main__":
    unittest.main()
