"""Testes de tool/midi_partitura.py (passos 01 a 05 do plano 22).

Rodar com: cd tool && python -m unittest test_midi_partitura -v
(ou pytest tool/; sem mido, o arquivo é pulado; sem music21, as classes de MusicXML são puladas)
"""

import contextlib
import io
import os
import tempfile
import unittest
import xml.etree.ElementTree as ET
import zipfile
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

    def test_armadura_menor_marca_o_modo(self):
        r = self.ler(trilha((0, mido.MetaMessage("key_signature", key="Dm")),
                            (0, on(60)), (480, off(60))))
        self.assertTrue(r.menor)
        r = self.ler(trilha((0, mido.MetaMessage("key_signature", key="Eb")),
                            (0, on(60)), (480, off(60))))
        self.assertFalse(r.menor)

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

    def test_figura_comum_quando_o_erro_cabe_na_tolerancia(self):
        # 1/6 e 0,4 caem em figuras comuns (1/4 e 3/8) sem passar de 1/12 de erro; a tercina de
        # grade de tercina (1/3) continua tercina.
        self.assertEqual(m._figura_para(F(1, 6), False), F(1, 4))
        self.assertEqual(m._figura_para(F(2, 5), False), F(3, 8))
        self.assertEqual(m._figura_para(F(1, 3), True), F(1, 3))

    def test_excesso_pequeno_na_barra_para_na_barra(self):
        # Excesso de 1/24 sobre a barra (em 4) não vira pedaço ligado de 1/8 no compasso seguinte;
        # excesso de 1/8 continua ligado.
        barras = [F(0), F(4), F(8)]
        self.assertEqual(m._fim_na_barra(F(3, 4), F(4) + F(1, 24), barras), F(4))
        self.assertEqual(m._fim_na_barra(F(3, 4), F(4) + F(1, 8), barras), F(4) + F(1, 8))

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

    def test_duracao_minima_e_um_passo_fino(self):
        # A grade dos inícios (1/4) não é o mínimo das durações: o mínimo é 1/24.
        self.assertEqual(saida(midi((60, 0, 1, 0))), [((60,), F(0), F(1, 24), 0)])

    def test_fusa_em_grade_de_semicolcheia_continua_fusa(self):
        self.assertEqual(saida(midi((60, 0, 60, 0), (62, 480, 540, 0))),
                         [((60,), F(0), F(1, 8), 0), ((62,), F(1), F(1, 8), 0)])

    def test_colcheia_em_grade_de_semicolcheia_continua_colcheia(self):
        self.assertEqual(saida(midi((60, 0, 240, 0), (62, 480, 720, 0))),
                         [((60,), F(0), F(1, 2), 0), ((62,), F(1), F(1, 2), 0)])

    def test_vazio(self):
        self.assertEqual(m.limpar(midi()), [])


def nl(alturas, inicio, duracao, faixa=0):
    """NotaLimpa em semínimas, como sai de limpar()."""
    return m.NotaLimpa(tuple(alturas), F(inicio), F(duracao), faixa)


def mi(faixas=("Piano right", "Piano left"), compassos=((0, 4, 4),), ppq=480):
    return m.Midi(ppq=ppq, notas=[], compassos=list(compassos), armadura=None,
                  faixas=list(faixas))


def sons(pauta):
    return [(e.alturas, e.inicio, e.duracao) for c in pauta.vozes_por_compasso
            for voz in c for e in voz.eventos if isinstance(e, m.Som)]


def pausas(pauta, compasso):
    return [(e.inicio, e.duracao) for voz in pauta.vozes_por_compasso[compasso]
            for e in voz.eventos if isinstance(e, m.Pausa)]


class AtribuirTest(unittest.TestCase):
    def test_duas_faixas_com_right_e_left(self):
        p = m.atribuir([nl((60,), 0, 1, 0), nl((48,), 0, 1, 1)], mi())
        self.assertEqual(sons(p.direita), [((60,), F(0), F(1))])
        self.assertEqual(sons(p.esquerda), [((48,), F(0), F(1))])

    def test_nome_com_erro_de_digitacao(self):
        p = m.atribuir([nl((60,), 0, 1, 0), nl((48,), 0, 1, 1)],
                       mi(faixas=("piaro rigth", "Piano lft")))
        self.assertEqual(sons(p.direita), [((60,), F(0), F(1))])
        p = m.atribuir([nl((60,), 0, 1, 0), nl((48,), 0, 1, 1)],
                       mi(faixas=("Piano lft", "piaro rigth")))
        self.assertEqual(sons(p.direita), [((48,), F(0), F(1))])

    def test_duas_faixas_sem_nome_a_mais_aguda_e_direita(self):
        p = m.atribuir([nl((48,), 0, 1, 0), nl((72,), 0, 1, 1)], mi(faixas=("", "")))
        self.assertEqual(sons(p.direita), [((72,), F(0), F(1))])
        self.assertEqual(sons(p.esquerda), [((48,), F(0), F(1))])

    def test_uma_faixa_dividida_em_60_com_zona_na_mao_anterior(self):
        notas = [nl((65,), 0, 1), nl((50,), 1, 1), nl((60,), 2, 1), nl((62,), 3, 1),
                 nl((63,), 4, 1), nl((58,), 5, 1)]
        p = m.atribuir(notas, mi(faixas=("Piano",)))
        self.assertEqual([s[0][0] for s in sons(p.direita)], [65, 63, 58])
        self.assertEqual([s[0][0] for s in sons(p.esquerda)], [50, 60, 62])

    def test_compasso_vazio_vira_pausa_inteira(self):
        p = m.atribuir([nl((60,), 0, 1, 0), nl((60,), 9, 1, 0)], mi())
        self.assertEqual(p.compassos[1].inicio, 4)
        self.assertEqual(p.esquerda.vozes_por_compasso[1],
                         [m.Voz(1, [m.Pausa(F(4), F(4), compasso_inteiro=True)])])

    def test_tres_sons_sobrepostos_nunca_dao_tres_vozes(self):
        p = m.atribuir([nl((48,), 0, 4, 0), nl((60,), 1, 2, 0), nl((64,), 2, 2, 0)], mi())
        self.assertLessEqual(p.direita.vozes_max(), 2)
        notas_soando = {a for s in sons(p.direita) for a in s[0]}
        self.assertEqual(notas_soando, {48, 60, 64})

    def test_nao_divide_quando_nao_reduz_figuras(self):
        # L (48) de 0 a 4 com M (60) de 1 a 2: uma voz (3 figuras) é menos que duas (4).
        p = m.atribuir([nl((48,), 0, 4, 0), nl((60,), 1, 1, 0)], mi())
        self.assertEqual(p.direita.vozes_max(), 1)

    def test_troca_de_formula_no_meio(self):
        p = m.atribuir([nl((60,), 0, 1, 0), nl((60,), 4, 1, 0)],
                       mi(compassos=((0, 4, 4), (1920, 3, 4))))
        self.assertEqual([c.formula for c in p.compassos], ["4/4", "3/4"])
        self.assertEqual((p.compassos[1].inicio, p.compassos[1].duracao), (4, 3))

    def test_pausa_nao_cruza_a_batida_forte(self):
        p = m.atribuir([nl((60,), 0, 1, 0), nl((60,), 3, 1, 0)], mi())
        self.assertEqual(pausas(p.direita, 0), [(F(1), F(1)), (F(2), F(1))])

    def test_nota_que_cruza_a_barra_fica_ligada(self):
        p = m.atribuir([nl((60,), 3, 2, 0)], mi())
        self.assertEqual(sons(p.direita), [((60,), F(3), F(1)), ((60,), F(4), F(1))])
        sons_por_compasso = [[e for e in p.direita.vozes_por_compasso[i][0].eventos
                              if isinstance(e, m.Som)][0] for i in (0, 1)]
        self.assertEqual(sons_por_compasso[0].ligadas_depois, frozenset({60}))
        self.assertEqual(sons_por_compasso[1].ligadas_antes, frozenset({60}))

    def test_legato_liga_a_sustentada_sem_repetir_o_ataque(self):
        # 36 de 0 a 2 é cortada pelo ataque de 60 no tempo 1. A parte do meio é um acorde, e a 36
        # segue ligada: não ataca de novo.
        p = m.atribuir([nl((36,), 0, 2, 0), nl((60,), 1, F(1, 4), 0)], mi())
        sons_ = [e for e in p.direita.vozes_por_compasso[0][0].eventos if isinstance(e, m.Som)]
        self.assertEqual([(e.alturas, e.inicio) for e in sons_],
                         [((36,), F(0)), ((36, 60), F(1)), ((36,), F(5, 4))])
        self.assertEqual([e.ligadas_antes for e in sons_],
                         [frozenset(), frozenset({36}), frozenset({36})])
        self.assertEqual([e.ligadas_depois for e in sons_],
                         [frozenset({36}), frozenset({36}), frozenset()])

    def test_duracao_que_nao_e_figura_vira_ligadas(self):
        # 5/4 não é figura: vira 1 e 1/4, ligadas, e a nota de 60 segue ligada entre as duas.
        p = m.atribuir([nl((60,), 0, F(5, 4), 0)], mi())
        sons_ = [e for e in p.direita.vozes_por_compasso[0][0].eventos if isinstance(e, m.Som)]
        self.assertEqual([(e.inicio, e.duracao) for e in sons_], [(F(0), F(1)), (F(1), F(1, 4))])
        self.assertEqual(sons_[0].ligadas_depois, frozenset({60}))
        self.assertEqual(sons_[1].ligadas_antes, frozenset({60}))

    def test_todas_as_partes_sao_figuras(self):
        # Durações fora de figura (31/16, 7/8, 13/12, 5/3) viram figuras ligadas, sem pontos demais.
        notas = [nl((60,), 0, F(31, 16), 0), nl((62,), 4, F(7, 8), 0), nl((64,), 8, F(13, 12), 0),
                 nl((48,), 0, F(5, 3), 1)]
        p = m.atribuir(notas, mi(compassos=((0, 4, 4),)))
        duracoes = [e.duracao for pauta in (p.direita, p.esquerda)
                    for c in pauta.vozes_por_compasso for voz in c for e in voz.eventos]
        self.assertTrue(duracoes)
        self.assertTrue(all(d in m.FIGURAS for d in duracoes), duracoes)


def mesma_pauta(alturas, faixa=0):
    """Uma nota por tempo, na faixa dada (0 = direita, 1 = esquerda, com mi())."""
    return [nl((a,), i, 1, faixa) for i, a in enumerate(alturas)]


class ClaveTest(unittest.TestCase):
    def test_caso_comum_direita_sol_esquerda_fa(self):
        p = m.atribuir([nl((60, 64), 0, 1, 0), nl((48, 52), 0, 1, 1)], mi())
        m.escolher_claves(p)
        self.assertEqual((p.direita.clave, p.esquerda.clave), ("sol", "fá"))

    def test_pauta_direita_grave_muda_de_clave(self):
        # 7 de 10 notas abaixo de 48 é exatamente 70%: não passa, a clave fica em sol.
        p = m.atribuir(mesma_pauta([36, 40, 43, 36, 40, 43, 36, 64, 64, 64]), mi())
        m.escolher_claves(p)
        self.assertEqual(p.direita.clave, "sol")
        # 8 de 10 é mais de 70%: a clave inverte para fá.
        p = m.atribuir(mesma_pauta([36, 40, 43, 36, 40, 43, 36, 40, 64, 64]), mi())
        m.escolher_claves(p)
        self.assertEqual(p.direita.clave, "fá")

    def test_pauta_esquerda_aguda_muda_de_clave(self):
        p = m.atribuir(mesma_pauta([76, 79, 84, 76, 79, 84, 76, 79, 84, 76], faixa=1), mi())
        m.escolher_claves(p)
        self.assertEqual(p.esquerda.clave, "sol")


class ArmaduraTest(unittest.TestCase):
    def test_armadura_do_arquivo_tem_prioridade(self):
        p = m.atribuir([nl((66,), 0, 1, 0)], mi())
        midi = m.Midi(ppq=480, notas=[], compassos=[(0, 4, 4)], armadura=-3, faixas=[],
                      menor=True)
        m.escolher_armadura(p, midi)
        self.assertEqual((p.armadura, p.menor), (-3, True))

    def test_empate_de_semitons_fica_com_menos_acidentes(self):
        # Nenhum semitom entre as notas: todos os tons empatam em zero, fica dó maior.
        p = m.atribuir([nl((60,), 0, 1, 0), nl((67,), 1, 1, 0), nl((60,), 2, 1, 0)], mi())
        m.escolher_armadura(p, mi())
        self.assertEqual(p.armadura, 0)

    def test_semitons_escolhem_o_tom(self):
        # Fá sustenido e Sol se sucedem por semitom: cabe em Sol maior (1 acidente) e em
        # Ré maior (2); empata, e vence Sol maior.
        p = m.atribuir([nl((66,), 0, 1, 0), nl((67,), 1, 1, 0), nl((66,), 2, 1, 0),
                        nl((67,), 3, 1, 0)], mi())
        m.escolher_armadura(p, mi())
        self.assertEqual(p.armadura, 1)


class GrafiaTest(unittest.TestCase):
    def test_sol_maior_fa_sustenido_da_escala(self):
        self.assertEqual(m.grafar(66, 1, None), ("F", "#"))
        self.assertEqual(m.grafar(65, 1, None), ("F", ""))  # fá natural cromático

    def test_mi_bemol_maior_sol_bemol_cromatico(self):
        self.assertEqual(m.grafar(66, -3, None), ("G", "b"))
        self.assertEqual(m.grafar(63, -3, None), ("E", "b"))  # mi bemol da escala
        self.assertEqual(m.grafar(61, -3, None), ("D", "b"))

    def test_re_menor_sensivel_sustenido(self):
        self.assertEqual(m.grafar(61, -1, None, menor=True), ("C", "#"))
        self.assertEqual(m.grafar(61, -1, None), ("D", "b"))  # no maior de fá, é ré bemol

    def test_do_maior_sobe_com_sustenido_e_desce_com_bemol(self):
        self.assertEqual(m.grafar(61, 0, None), ("C", "#"))
        self.assertEqual(m.grafar(61, 0, 60), ("C", "#"))
        self.assertEqual(m.grafar(61, 0, 61), ("C", "#"))
        self.assertEqual(m.grafar(61, 0, 62), ("D", "b"))

    def test_do_bemol_maior_tonica_e_dobrada_nao(self):
        # Dó♭ (59) é Si3 em som, mas é a tônica de Dó bemol maior: sai como Cb (oitava à parte).
        self.assertEqual(m.grafar(59, -7, None), ("C", "b"))

    def test_re_sustenido_menor_sensivel_dobrado_vira_natural(self):
        # Ré sustenido menor teria Dó dobrado sustenido de sensível: fica o Ré natural.
        self.assertEqual(m.grafar(62, 6, None, menor=True), ("D", ""))

    def test_nunca_dobrado_e_sempre_a_classe_certa(self):
        for armadura in range(-7, 8):
            for menor in (False, True):
                for altura in range(21, 109):
                    for contexto in (None, altura - 1, altura + 1):
                        letra, alt = m.grafar(altura, armadura, contexto, menor)
                        msg = (armadura, menor, altura, contexto, letra, alt)
                        self.assertIn(alt, ("", "#", "b"), msg)
                        self.assertEqual((m.PC_LETRA[letra] + m.ALTERACAO[alt]) % 12,
                                         altura % 12, msg)


def destacar(*notas, compassos=((0, 4, 4),)):
    """notas da direita: (altura, início, duração) -> ({(início, duração)}, {inícios com ponto})."""
    p = m.atribuir([nl((a,), i, d) for a, i, d in notas] + [nl((36,), 0, 4, 1)],
                   mi(compassos=compassos), staccato=True)
    return ({(i, d) for _, i, d in sons(p.direita)}, {i for mao, _, i in p.staccatos})


class DestacarTest(unittest.TestCase):
    def test_curta_antes_da_proxima_colcheia_vira_colcheia_com_ponto(self):
        figuras, pontos = destacar((72, 0, F(1, 8)), (72, F(1, 2), F(1, 4)), (79, 1, 3))
        self.assertEqual(figuras, {(0, F(1, 2)), (F(1, 2), F(1, 2)), (1, 3)})
        self.assertEqual(pontos, {0, F(1, 2)})

    def test_tres_oitavos_com_um_tempo_livre_vira_seminima(self):
        figuras, pontos = destacar((67, 0, F(3, 8)), (67, 1, F(3, 8)), (72, 2, 2))
        self.assertEqual(figuras, {(0, 1), (1, 1), (2, 2)})
        self.assertEqual(pontos, {0, 1})

    def test_semicolcheia_com_um_tempo_livre_vira_colcheia_e_pausa(self):
        figuras, pontos = destacar((67, 0, F(1, 4)), (72, 1, 3))
        self.assertEqual((figuras, pontos), ({(0, F(1, 2)), (1, 3)}, {0}))

    def test_colcheia_exata_com_pausa_fica_como_esta(self):
        figuras, pontos = destacar((67, 0, F(1, 2)), (72, 1, 3))
        self.assertEqual((figuras, pontos), ({(0, F(1, 2)), (1, 3)}, set()))

    def test_colcheias_em_tempos_seguidos_viram_seminimas_com_ponto(self):
        figuras, pontos = destacar((69, 0, 1), *((81, t, F(1, 2)) for t in (1, 2, 3)))
        self.assertEqual((figuras, pontos), ({(t, 1) for t in range(4)}, {1, 2, 3}))
        # no contratempo, ou com outra nota no meio do tempo, ficam como estão
        _, pontos = destacar(*((81, F(1, 2) + t, F(1, 2)) for t in range(3)))
        self.assertEqual(pontos, set())
        _, pontos = destacar(*((81, t, F(1, 2)) for t in range(3)),
                             *((81, t + F(11, 12), F(1, 12)) for t in range(3)))
        self.assertEqual(pontos, set())
        _, pontos = destacar(*((81, F(t, 2), F(1, 2)) for t in range(8)))
        self.assertEqual(pontos, set())

    def test_fim_de_sequencia_de_semicolcheias_nao_e_destacado(self):
        notas = [(60 + k, F(k, 4), F(1, 4)) for k in range(5)]
        figuras, pontos = destacar(*notas, (72, 2, 2))
        self.assertIn((1, F(1, 4)), figuras)
        self.assertEqual(pontos, set())

    def test_nao_passa_da_barra_nem_sai_da_divisao(self):
        figuras, pontos = destacar((67, F(15, 4), F(1, 8)), (72, 5, 1))
        self.assertIn((F(15, 4), F(1, 8)), figuras)
        self.assertEqual(pontos, set())

    def test_nota_longa_segurada_na_mesma_mao_continua(self):
        figuras, pontos = destacar((60, 0, 4), (72, 0, F(1, 4)), (74, F(1, 2), F(1, 4)),
                                   (76, 1, 3))
        self.assertEqual(pontos, {0, F(1, 2)})

    def test_sem_a_opcao_nada_muda(self):
        p = m.atribuir([nl((72,), 0, F(1, 8)), nl((72,), F(1, 2), F(1, 8))], mi())
        self.assertEqual(p.staccatos, frozenset())
        self.assertEqual({d for _, _, d in sons(p.direita)}, {F(1, 8)})


def faixa_com_nome(nome, *eventos):
    return trilha((0, mido.MetaMessage("track_name", name=nome)), *eventos)


def compassos_fecham(raiz):
    """Cada voz de cada pauta de cada compasso soma a fórmula (como a régua mede)."""
    for parte in raiz.findall("part"):
        divisoes, (beats, tipo) = 1, (4, 4)
        for medida in parte.findall("measure"):
            soma = {}
            for el in medida:
                if el.tag == "attributes":
                    if el.findtext("divisions"):
                        divisoes = int(el.findtext("divisions"))
                    if el.find("time") is not None:
                        beats = int(el.find("time").findtext("beats"))
                        tipo = int(el.find("time").findtext("beat-type"))
                elif el.tag == "note" and el.find("chord") is None:
                    chave = (el.findtext("staff", "1"), el.findtext("voice", "1"))
                    soma[chave] = soma.get(chave, 0) + int(el.findtext("duration", "0"))
            esperado = beats * 4 * divisoes // tipo
            if not soma or any(t != esperado for t in soma.values()):
                return False
    return True


def alturas_xml(raiz, pauta="1"):
    """(altura MIDI, letra, alteração) das notas escritas na pauta, na ordem do XML."""
    base = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    saida = []
    for nota in raiz.iter("note"):
        p = nota.find("pitch")
        if p is None or nota.findtext("staff", "1") != pauta:
            continue
        alter = int(float(p.findtext("alter", "0")))
        midi = 12 * (int(p.findtext("octave")) + 1) + base[p.findtext("step")] + alter
        saida.append((midi, p.findtext("step"), alter))
    return saida


class XmlTest(unittest.TestCase):
    """Passo 05: MusicXML e MXL. Precisa de music21 (o venv de dist/piloto-midi tem)."""

    def setUp(self):
        try:
            import music21  # noqa: F401
        except ImportError:
            self.skipTest("music21 ausente")
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.pasta = tmp.name

    def converter(self, *faixas, ppq=480, nome="x"):
        mid = mido.MidiFile(type=1, ticks_per_beat=ppq)
        for mensagens in faixas:
            track = mido.MidiTrack()
            track.extend(mensagens)
            mid.tracks.append(track)
        entrada = os.path.join(self.pasta, nome + ".mid")
        mid.save(entrada)
        saida = os.path.join(self.pasta, "saida")
        resultado = m.converter(entrada, saida)
        return resultado, os.path.join(saida, nome + ".musicxml")

    def texto(self, caminho):
        with open(caminho, encoding="utf-8") as fh:
            return fh.read()

    def raiz(self, caminho):
        return ET.parse(caminho).getroot()


class ParaMusicxmlTest(XmlTest):
    def test_converter_devolve_medidas_e_grava_musicxml_e_mxl(self):
        r, xml = self.converter(faixa_com_nome("Piano right", (0, on(60)), (480, off(60))),
                                faixa_com_nome("Piano left", (0, on(48)), (480, off(48))))
        self.assertNotIn("erro", r)
        self.assertEqual((r["notas_midi"], r["grade"], r["vozes_max"]), (2, "1/4", 1))
        self.assertGreater(r["tamanho_kb"], 0)
        self.assertTrue(os.path.exists(xml))
        self.assertTrue(os.path.exists(xml[:-len(".musicxml")] + ".mxl"))

    def test_a_mesma_partitura_gera_os_mesmos_bytes(self):
        faixas = (faixa_com_nome("Piano right", (0, on(60)), (480, off(60))),
                  faixa_com_nome("Piano left", (0, on(48)), (480, off(48))))
        bytes_ = []
        for _ in range(2):
            _, xml = self.converter(*faixas)
            with open(xml[:-len(".musicxml")] + ".mxl", "rb") as fh:
                bytes_.append(fh.read())
        self.assertEqual(*bytes_)
        self.assertEqual([p.get("id") for p in self.raiz(xml).iter("part")], ["P1"])
        self.assertNotIn("encoding-date", self.texto(xml))

    def test_mxl_tem_container_e_o_musicxml_dentro(self):
        _, xml = self.converter(faixa_com_nome("Piano right", (0, on(60)), (480, off(60))),
                                faixa_com_nome("Piano left", (0, on(48)), (480, off(48))))
        with zipfile.ZipFile(xml[:-len(".musicxml")] + ".mxl") as z:
            rootfile = ET.fromstring(z.read("META-INF/container.xml")).find(".//rootfile")
            self.assertEqual(rootfile.get("full-path"), "x.musicxml")
            self.assertEqual(ET.fromstring(z.read("x.musicxml")).tag, "score-partwise")

    def test_pausas_entram_no_xml_e_sao_visiveis(self):
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, on(60)), (480, off(60)), (1440, on(62)),
                           (1920, off(62))),
            faixa_com_nome("Piano left", (0, on(48)), (1920, off(48))))
        texto = self.texto(xml)
        self.assertGreaterEqual(texto.count("<rest"), 2)
        self.assertNotIn('print-object="no"', texto)

    def test_compassos_fecham_em_cada_voz_e_pauta(self):
        _, xml = self.converter(
            faixa_com_nome("Piano right", (720, on(60)), (1200, off(60)), (1920, on(62)),
                           (3000, off(62))),
            faixa_com_nome("Piano left", (0, on(36)), (2880, off(36))))
        self.assertTrue(compassos_fecham(self.raiz(xml)))

    def test_clave_armadura_e_vozes_no_xml(self):
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, mido.MetaMessage("key_signature", key="Eb")),
                           (0, on(63)), (480, off(63)), (0, on(67)), (480, off(67))),
            faixa_com_nome("Piano left", (0, on(36)), (480, off(36))))
        raiz = self.raiz(xml)
        self.assertEqual(raiz.find(".//key/fifths").text, "-3")
        claves = {c.get("number"): c.findtext("sign") for c in raiz.iter("clef")}
        self.assertEqual(claves, {"1": "G", "2": "F"})
        self.assertLessEqual({v.text for v in raiz.iter("voice")}, {"1", "2"})

    def test_ligadura_entre_compassos(self):
        _, xml = self.converter(
            faixa_com_nome("Piano right", (960, on(60)), (2400, off(60))),
            faixa_com_nome("Piano left", (0, on(36)), (1920, off(36))))
        texto = self.texto(xml)
        self.assertIn('<tie type="start" />', texto)
        self.assertIn('<tie type="stop" />', texto)

    def test_ligadura_por_altura_no_acorde(self):
        # 36 de 0 a 2, cortada pelo 60 no tempo 1 (de 1 a 1,25): a 36 do acorde fica ligada nas
        # duas pontas, e a 60 não tem ligadura.
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, on(36)), (960, off(36)), (480, on(60)),
                           (600, off(60))),
            faixa_com_nome("Piano left", (0, on(24)), (1920, off(24))))
        ties = {}
        for nota in self.raiz(xml).iter("note"):
            p = nota.find("pitch")
            if p is None or nota.findtext("staff", "1") != "1":
                continue
            base = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
            midi = 12 * (int(p.findtext("octave")) + 1) + base[p.findtext("step")] + int(
                float(p.findtext("alter", "0")))
            ties.setdefault(midi, []).append({t.get("type") for t in nota.findall("tie")})
        self.assertEqual(ties[36], [{"start"}, {"stop", "start"}, {"stop"}])
        self.assertEqual(ties[60], [set()])

    def test_tercinas_repetidas_sobre_nota_ligada_nao_se_fundem(self):
        # 53 três vezes em tercina sobre a 41 segurada: o music21 fundia as três numa semínima.
        repetidas = [x for k in range(3) for x in ((160 * k, on(53)), (160 * (k + 1), off(53)))]
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, on(72)), (1920, off(72))),
            faixa_com_nome("Piano left", *sorted([(0, on(41)), (480, off(41)), *repetidas],
                                                 key=lambda x: (x[0], x[1].type == "note_on"))))
        fas = [n for n in self.raiz(xml).iter("note")
               if (n.findtext("pitch/step"), n.findtext("pitch/octave")) == ("F", "3")]
        self.assertEqual(len(fas), 3)
        self.assertFalse(any(n.findall("tie") for n in fas))

    def test_nenhuma_nota_com_mais_de_um_ponto(self):
        # Nota longa (31/8 de semínima, quase um compasso de 4/4): nenhuma figura com mais de um
        # ponto no MusicXML.
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, on(60)), (1860, off(60))),
            faixa_com_nome("Piano left", (0, on(36)), (1920, off(36))))
        raiz = self.raiz(xml)
        self.assertTrue(all(len(n.findall("dot")) <= 1 for n in raiz.iter("note")))

    def test_tercina_vira_tuplet_3_2(self):
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, on(60)), (160, off(60)), (160, on(62)),
                           (320, off(62)), (320, on(64)), (480, off(64))),
            faixa_com_nome("Piano left", (0, on(36)), (1920, off(36))))
        self.assertIn("<actual-notes>3</actual-notes>", self.texto(xml))

    def test_grafia_no_xml_tem_a_altura_midi(self):
        # Sol maior (um sustenido): Fá# da escala, Fá natural, Dó#, Si♭, Fá#, Si (59, sem acidente).
        alturas = [66, 65, 61, 70, 66, 59]
        _, xml = self.converter(
            faixa_com_nome("Piano right", (0, mido.MetaMessage("key_signature", key="G")),
                           *[t for i, a in enumerate(alturas)
                             for t in ((480 * i, on(a)), (480 * i + 480, off(a)))]),
            faixa_com_nome("Piano left", (0, on(36)), (480 * len(alturas), off(36))))
        escritas = alturas_xml(self.raiz(xml))
        self.assertEqual([midi for midi, _, _ in escritas], alturas)
        self.assertEqual((escritas[0][1], escritas[0][2]), ("F", 1))

    def test_staccato_no_xml_e_so_na_versao_do_catalogo(self):
        faixas = (faixa_com_nome("Piano right", (0, on(67)), (180, off(67)), (480, on(67)),
                                 (660, off(67)), (960, on(72)), (1920, off(72))),
                  faixa_com_nome("Piano left", (0, on(36)), (1920, off(36))))
        _, literal = self.converter(*faixas)
        self.assertNotIn("<staccato", self.texto(literal))
        r = m.converter(os.path.join(self.pasta, "x.mid"), self.pasta, staccato=True, prefixo="pm-")
        self.assertEqual(r["staccatos"], 2)
        direita = [n for n in self.raiz(os.path.join(self.pasta, "pm-x.musicxml")).iter("note")
                   if n.findtext("staff", "1") == "1"]
        self.assertEqual([(n.findtext("type"), n.find(".//staccato") is not None)
                          for n in direita],
                         [("quarter", True), ("quarter", True), ("half", False)])

    def test_erro_vira_dicionario(self):
        r = m.converter(os.path.join(self.pasta, "nao_existe.mid"), os.path.join(self.pasta, "s"))
        self.assertIn("erro", r)

    def test_cli_src_converte_a_pasta(self):
        origem, destino = os.path.join(self.pasta, "midis"), os.path.join(self.pasta, "xml")
        os.makedirs(origem)
        for nome in ("a", "b"):
            mid = mido.MidiFile(type=1, ticks_per_beat=480)
            track = mido.MidiTrack()
            track.extend(faixa_com_nome("Piano right", (0, on(60)), (480, off(60))))
            mid.tracks.append(track)
            mid.save(os.path.join(origem, nome + ".mid"))
        with contextlib.redirect_stdout(io.StringIO()) as saida:
            codigo = m.main(["--src", origem, "--out", destino])
        self.assertEqual(codigo, 0)
        self.assertIn("a.mid: notas_midi=1", saida.getvalue())
        self.assertTrue(os.path.exists(os.path.join(destino, "b.mxl")))


if __name__ == "__main__":
    unittest.main()
