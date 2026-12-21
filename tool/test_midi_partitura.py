"""Testes de tool/midi_partitura.py (passo 01 do plano 22).

Rodar com: cd tool && python -m unittest test_midi_partitura -v
(ou pytest tool/; sem mido, o arquivo é pulado)
"""

import os
import tempfile
import unittest

try:
    import mido
except ImportError:
    raise unittest.SkipTest("mido ausente")

import midi_partitura as m


def on(altura, vel=64, canal=0):
    return mido.Message("note_on", note=altura, velocity=vel, channel=canal)


def off(altura, canal=0):
    return mido.Message("note_off", note=altura, velocity=0, channel=canal)


def trilha(*eventos):
    """eventos: (tick absoluto, mensagem). Devolve as mensagens com o delta em `time`."""
    saida, anterior = [], 0
    for tick, msg in sorted(eventos, key=lambda e: e[0]):
        msg.time = tick - anterior
        saida.append(msg)
        anterior = tick
    return saida


class LerMidiTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.pasta = tmp.name

    def salvar(self, *faixas, ppq=480):
        mid = mido.MidiFile(type=1, ticks_per_beat=ppq)
        for mensagens in faixas:
            track = mido.MidiTrack()
            track.extend(mensagens)
            mid.tracks.append(track)
        caminho = os.path.join(self.pasta, "x.mid")
        mid.save(caminho)
        return caminho

    def ler(self, *faixas, ppq=480):
        return m.ler_midi(self.salvar(*faixas, ppq=ppq))

    def test_duas_notas_simples(self):
        r = self.ler(trilha((0, on(60)), (240, on(64)), (480, off(60)), (720, off(64))))
        self.assertEqual(r.ppq, 480)
        self.assertEqual([(n.altura, n.inicio, n.fim, n.faixa) for n in r.notas],
                         [(60, 0, 480, 0), (64, 240, 720, 0)])

    def test_nota_repetida_sobreposta_fecha_a_mais_antiga(self):
        r = self.ler(trilha((0, on(60)), (100, on(60)), (200, off(60)), (300, off(60))))
        self.assertEqual([(n.inicio, n.fim) for n in r.notas], [(0, 200), (100, 300)])

    def test_note_on_velocity_zero_fecha_a_nota(self):
        r = self.ler(trilha((0, on(60)), (480, on(60, vel=0))))
        self.assertEqual([(n.inicio, n.fim) for n in r.notas], [(0, 480)])

    def test_compasso_6_8(self):
        r = self.ler(trilha((0, mido.MetaMessage("time_signature", numerator=6, denominator=8)),
                            (0, on(60)), (480, off(60))))
        self.assertEqual(r.compassos, [(0, 6, 8)])

    def test_sem_compasso_vale_4_4(self):
        r = self.ler(trilha((0, on(60)), (480, off(60))))
        self.assertEqual(r.compassos, [(0, 4, 4)])

    def test_armadura_pela_meta_e_pela_relativa_maior(self):
        casos = {"Eb": -3, "F#": 6, "Dm": -1, "F#m": 3, "C": 0}
        for nome, esperado in casos.items():
            with self.subTest(armadura=nome):
                r = self.ler(trilha((0, mido.MetaMessage("key_signature", key=nome)),
                                    (0, on(60)), (480, off(60))))
                self.assertEqual(r.armadura, esperado)

    def test_faixa_nomeada(self):
        r = self.ler(
            trilha((0, mido.MetaMessage("track_name", name="Tempo"))),
            trilha((0, mido.MetaMessage("track_name", name="Piano right")),
                   (0, on(60)), (480, off(60))),
        )
        self.assertEqual(r.faixas, ["Piano right"])
        self.assertEqual(r.notas[0].faixa, 0)

    def test_nota_aberta_fecha_no_ultimo_tick_do_arquivo(self):
        r = self.ler(trilha((0, on(60))), trilha((0, on(67)), (960, off(67))))
        por_altura = {n.altura: (n.inicio, n.fim) for n in r.notas}
        self.assertEqual(por_altura[60], (0, 960))
        self.assertEqual(por_altura[67], (0, 960))

    def test_fim_igual_ao_inicio_ganha_um_tick(self):
        r = self.ler(trilha((0, on(60)), (0, off(60))))
        self.assertEqual([(n.inicio, n.fim) for n in r.notas], [(0, 1)])


if __name__ == "__main__":
    unittest.main()
