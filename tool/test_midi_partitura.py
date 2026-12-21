"""Testes de tool/midi_partitura.py (passos 01 e 02 do plano 22).

Rodar com: cd tool && python -m unittest test_midi_partitura -v
(ou pytest tool/; sem mido, o arquivo é pulado)
"""

import os
import tempfile
import unittest
from fractions import Fraction as F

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


def midi(*notas, ppq=480):
    """notas: (altura, início, fim, faixa) em ticks, como sai de ler_midi."""
    return m.Midi(ppq=ppq, notas=[m.Nota(*n) for n in notas], compassos=[(0, 4, 4)],
                  armadura=None, faixas=["Piano right", "Piano left"])


def saida(midi_):
    return [(n.alturas, n.inicio, n.duracao, n.faixa) for n in m.limpar(midi_)]


class EscolherGradeTest(unittest.TestCase):
    def test_quarto_de_semimina_so_com_semicolcheias(self):
        self.assertEqual(m.escolher_grade([F(k, 4) for k in range(40)]), F(1, 4))

    def test_sexto_para_tercinas_de_semicolcheia(self):
        self.assertEqual(m.escolher_grade([F(k, 6) for k in range(40)]), F(1, 6))

    def test_limite_de_97_por_cento(self):
        na_grade = [F(k, 4) for k in range(97)]
        self.assertEqual(m.escolher_grade(na_grade + [F(1, 8)] * 3), F(1, 4))
        self.assertEqual(m.escolher_grade(na_grade[:96] + [F(1, 8)] * 4), F(1, 8))

    def test_vinte_e_quatro_quando_nenhuma_serve(self):
        self.assertEqual(m.escolher_grade([F(k, 24) for k in (1, 5, 7, 11, 13, 17, 19, 23)]),
                         F(1, 24))


class LimparTest(unittest.TestCase):
    def test_legato_na_mesma_altura_cortado(self):
        self.assertEqual(saida(midi((60, 0, 720, 0), (60, 480, 960, 0))),
                         [((60,), F(0), F(1), 0), ((60,), F(1), F(1), 0)])

    def test_repetida_sobreposta_no_mesmo_passo_vira_uma(self):
        # 40 notas em semicolcheia (grade 1/4) numa faixa, e a altura 60 repetida na outra
        # faixa: 240 e 250 ticks caem no mesmo passo, e fica só a segunda.
        fundo = [(70, 120 * k, 120 * k + 120, 1) for k in range(40)]
        r = m.limpar(midi(*fundo, (60, 240, 360, 0), (60, 250, 480, 0)))
        sessenta = [n for n in r if n.alturas == (60,)]
        self.assertEqual([(n.inicio, n.duracao) for n in sessenta], [(F(1, 2), F(1, 2))])

    def test_durações_030_e_028_viram_025(self):
        r = saida(midi((60, 0, 300, 0), (62, 1000, 1280, 0), ppq=1000))
        self.assertEqual([(n[1], n[2]) for n in r], [(F(0), F(1, 4)), (F(1), F(1, 4))])

    def test_tercina_de_colcheia_fica_em_um_terco(self):
        r = saida(midi((60, 0, 160, 0), (62, 160, 320, 0)))
        self.assertEqual(r, [((60,), F(0), F(1, 3), 0), ((62,), F(1, 3), F(1, 3), 0)])

    def test_pontuada_fica_pontuada(self):
        self.assertEqual(saida(midi((60, 0, 720, 0))), [((60,), F(0), F(3, 2), 0)])

    def test_acorde_agrupado(self):
        self.assertEqual(saida(midi((64, 0, 480, 0), (60, 0, 480, 0), (67, 0, 480, 0))),
                         [((60, 64, 67), F(0), F(1), 0)])

    def test_acordes_nao_misturam_maos(self):
        self.assertEqual(saida(midi((60, 0, 480, 0), (64, 0, 480, 1))),
                         [((60,), F(0), F(1), 0), ((64,), F(0), F(1), 1)])

    def test_pedal_longo_nao_e_cortado_por_outras_alturas(self):
        r = saida(midi((36, 0, 1920, 0), (60, 480, 960, 0), (62, 960, 1440, 0)))
        self.assertEqual(r[0], ((36,), F(0), F(4), 0))

    def test_duracao_minima_e_um_passo_da_grade(self):
        self.assertEqual(saida(midi((60, 0, 1, 0))), [((60,), F(0), F(1, 4), 0)])

    def test_vazio(self):
        self.assertEqual(m.limpar(midi()), [])


if __name__ == "__main__":
    unittest.main()
