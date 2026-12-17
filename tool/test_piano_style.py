"""Testes de tool/piano_style.py (passo 06). Rodar com: pytest tool/"""

import piano_style as ps


def nota(altura, dur, pauta, acorde=False, letra=0):
    passo, oitava = altura
    return (
        "<note>" + ("<chord/>" if acorde else "")
        + f"<pitch><step>{passo}</step><octave>{oitava}</octave></pitch>"
        + f"<duration>{dur}</duration><staff>{pauta}</staff>"
        + "".join(f'<lyric number="{i + 1}"><text>la</text></lyric>' for i in range(letra))
        + "</note>"
    )


def partitura(compasso, n=8):
    medidas = "".join(
        f'<measure number="{i + 1}">'
        + ("<attributes><divisions>2</divisions><staves>2</staves></attributes>" if i == 0 else "")
        + compasso + "</measure>" for i in range(n))
    return f'<score-partwise><part id="P1">{medidas}</part></score-partwise>'.encode()


VOLTA = "<backup><duration>8</duration></backup>"
DINAMICA = "<direction><direction-type><dynamics><p/></dynamics></direction-type></direction>"


def coral(letra=0):
    """Quatro semínimas a quatro vozes, duas em cada pauta."""
    cima = "".join(nota(("G", 4), 2, 1, letra=letra) + nota(("E", 4), 2, 1, True) for _ in range(4))
    baixo = "".join(nota(("C", 4), 2, 2) + nota(("C", 3), 2, 2, True) for _ in range(4))
    return cima + VOLTA + baixo


def melodia_acompanhada(letra=0):
    """Melodia em mínimas sobre colcheias na mão esquerda."""
    cima = "".join(nota(("G", 4), 4, 1, letra=letra) for _ in range(2))
    baixo = "".join(nota((p, 3), 1, 2) for p in "CEGECEGE")
    return cima + VOLTA + baixo


def motivo(compasso):
    return ps.motivo_nao_piano(ps.tracos(partitura(compasso)))


def test_coral_sem_letra():
    assert motivo(coral()) == "coral"


def test_hino_com_letra_e_canto():
    assert motivo(coral(letra=4)) == "canto"


def test_melodia_acompanhada_e_piano():
    assert motivo(melodia_acompanhada()) == ""


def test_arranjo_de_piano_com_letra_continua_piano():
    assert motivo(melodia_acompanhada(letra=1)) == ""


def test_acordes_com_dinamica_sao_piano():
    assert motivo(DINAMICA + coral()) == ""


def test_sem_notas():
    assert motivo("") == "sem notas"


def test_tempo_segue_backup_acorde_e_divisions():
    t = ps.tracos(partitura(coral(), n=1))
    assert t["ataques_juntos"] == 1.0
    assert t["ataques_4_notas"] == 1.0
    assert t["duracoes_distintas"] == 1.0
    t = ps.tracos(partitura(melodia_acompanhada(), n=1))
    assert t["ataques_juntos"] == 2 / 8  # 2 mínimas sobre 8 colcheias


def test_estrofes():
    assert ps.tracos(partitura(coral(letra=3)))["estrofes"] == 3.0


def test_ornamento_sem_duracao_nao_conta():
    ornamento = "<note><grace/><pitch><step>A</step><octave>4</octave></pitch><staff>1</staff></note>"
    assert ps.tracos(partitura(ornamento + coral())) == ps.tracos(partitura(coral()))
