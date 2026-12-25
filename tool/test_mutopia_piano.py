"""Testes de tool/mutopia_piano.py (pytest)."""

import select_piano as sp
import mutopia_piano as mp


def analise(partes):
    return sp.Analise(partes=[sp.Parte(pautas=p, notas_pauta2=n, medidas=m) for p, n, m in partes])


def test_piano_sem_exigir_claves():
    assert mp.motivo_de_saida(analise([(2, 20, 30)])) == ""


def test_quatro_maos_tres_pautas_e_uma_pauta_ficam_fora():
    assert mp.motivo_de_saida(analise([(4, 50, 30)])) == "4 pautas"
    assert mp.motivo_de_saida(analise([(3, 50, 30)])) == "3 pautas"
    assert mp.motivo_de_saida(analise([(1, 0, 30)])) == "1 pautas"


def test_duas_partes_pocas_notas_e_tamanho():
    assert mp.motivo_de_saida(analise([(2, 9, 9), (1, 9, 9)])) == "2 partes"
    assert mp.motivo_de_saida(analise([(2, 7, 30)])) == "poucas notas na pauta 2"
    assert mp.motivo_de_saida(analise([(2, 20, 3)])) == "compassos fora de 4 a 200"
    assert mp.motivo_de_saida(analise([(2, 20, 201)])) == "compassos fora de 4 a 200"


def test_peca_de_metodo_dispensa_o_minimo_de_notas_e_compassos():
    curta = analise([(2, 3, 2)])
    assert mp.motivo_de_saida(curta, de_metodo=True) == ""
    # mas continua tendo de ser uma parte de duas pautas
    assert mp.motivo_de_saida(analise([(1, 9, 9)]), de_metodo=True) == "1 pautas"
    assert mp.motivo_de_saida(analise([(2, 9, 9), (1, 9, 9)]), de_metodo=True) == "2 partes"
