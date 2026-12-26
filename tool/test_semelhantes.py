"""Testes da busca de partituras semelhantes (D29)."""

import io
import random
import zipfile

import semelhantes as se


def _linha(semente, n=80):
    r = random.Random(semente)
    return [r.randint(55, 80) for _ in range(n)]


def _obras(**linhas):
    return {h: se.trechos(l) for h, l in linhas.items()}


def test_mesma_musica_com_nota_errada_repeticao_e_outro_tom():
    a = _linha(1)
    errada = a.copy()
    errada[40] += 1
    pares = se.comparar(_obras(a=a, errada=errada, repetida=a + a,
                               outro_tom=[x + 5 for x in a], outra=_linha(2)))
    achados = {(x, y): s for x, y, s in pares}
    assert achados["a", "repetida"] == achados["a", "outro_tom"] == 1.0
    assert 0.8 < achados["a", "errada"] < 1
    assert not any("outra" in par for par in achados)


def test_obra_curta_e_escala_nao_entram():
    curta = _linha(3, 20)
    escala = list(range(40, 100))
    assert se.comparar(_obras(a=curta, b=curta, c=escala, d=escala)) == []


def test_linha_aguda_le_acorde_pausa_ligadura_e_duas_vozes():
    def nota(p, o, extra="", dur=1):
        return (f"<note>{extra}<pitch><step>{p}</step><octave>{o}</octave></pitch>"
                f"<duration>{dur}</duration></note>")
    xml = ("<score-partwise><part><measure><attributes><divisions>1</divisions></attributes>"
           + nota("C", 4) + nota("E", 4, "<chord/>") + "<note><rest/><duration>1</duration></note>"
           + nota("D", 4)
           + "<backup><duration>3</duration></backup>" + nota("C", 3, dur=3)
           + "</measure><measure>"
           + nota("D", 4).replace("</duration>", '</duration><tie type="stop"/>') + nota("F", 4)
           + "</measure></part></score-partwise>")
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        z.writestr("a.musicxml", xml)
    assert se.linha_aguda(b.getvalue()) == [64, 62, 65]
