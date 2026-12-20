"""Testes de tool/mutopia_duplicatas.py (pytest)."""

import mutopia_duplicatas as md


def test_sobrenome_e_chave():
    assert md.sobrenome("by J. S. Bach (1685–1750)") == "bach"
    assert md.sobrenome("by Frédéric Chopin (1810–1849)") == "chopin"
    assert md.chave_opus("Op. 28, No. 17") == "op28no17"
    assert md.chave_opus("BWV 846") == "bwv846"
    assert md.chave_opus("Opus 46 no. 1 (Craw 17)") == "op46no1craw17"
    assert md.chave_opus("Unknown") == ""


def test_casa_nao_confunde_numeros_nem_movimentos():
    t = md._titulo_plano("Prelude in G major Op.28 No.3")
    assert md.casa("op28no3", t)
    assert not md.casa("op28no30", t)
    assert not md.casa("op28", t)   # a obra inteira não casa com um prelúdio só
    assert not md.casa("op2", t)


def test_achar_duplicatas():
    mut = [
        {"hash": "mutopia-1", "composer": "by F. Chopin (1810–1849)"},
        {"hash": "mutopia-2", "composer": "by J. S. Bach (1685–1750)"},
        {"hash": "mutopia-3", "composer": "by J. S. Bach (1685–1750)"},
        {"hash": "mutopia-4", "composer": "by F. Chopin (1810–1849)"},
    ]
    opus = {"mutopia-1": "Op. 28, No. 3", "mutopia-2": "BWV 846", "mutopia-3": "BWV 846",
            "mutopia-4": ""}
    pdmx = [
        {"hash": "a", "composer": "", "title": "Frédéric Chopin: Prelude in G Op.28 No.3"},
        {"hash": "b", "composer": "J.S. Bach", "title": "Fuga 1 BWV 846"},
    ]
    # BWV 846 aparece em duas partituras (prelúdio e fuga): não é comparado
    assert md.achar_duplicatas(mut, opus, pdmx) == {"mutopia-1": "a"}
