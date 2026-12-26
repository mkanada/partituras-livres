"""Testes das correções conferidas à mão (D28)."""

import io
import zipfile

import pytest

import correcoes as co

NOTA = """<note><pitch><step>{p}</step>{a}<octave>3</octave></pitch><duration>1</duration>
<type>eighth</type><stem>down</stem><staff>{s}</staff></note>"""


def _nota(passo, pauta=2, alter=""):
    return NOTA.format(p=passo, s=pauta, a=alter)


def _mxl(compasso9: str) -> bytes:
    xml = (f'<score-partwise><part id="P1"><measure number="8">{_nota("F")}</measure>'
           f'<measure number="9" width="2">{compasso9}</measure></part></score-partwise>')
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        z.writestr("META-INF/container.xml", "<container/>")
        z.writestr("a.xml", xml)
    return b.getvalue()


def _xml(mxl: bytes) -> str:
    with zipfile.ZipFile(io.BytesIO(mxl)) as z:
        assert z.testzip() is None
        return z.read("a.xml").decode()


def _c(**m):
    return co.Correcao(**{"hash": "h", "campo": "nota", "de": "F3", "para": "F#3", "motivo": "m",
                          "compasso": "9", "pauta": "2", "vezes": 2, **m})


def test_corrige_so_o_compasso_e_a_pauta_pedidos():
    antes = _mxl(_nota("F") + _nota("D") + _nota("F", pauta=1) + _nota("F"))
    depois = _xml(co.corrigir_mxl(antes, [_c()]))
    assert depois.count("<alter>1</alter>") == 2
    # o sinal só na primeira: vale até o fim do compasso
    assert depois.count("<type>eighth</type><accidental>sharp</accidental>") == 1
    assert depois.count(_nota("F")) == 1  # o do compasso 8
    assert _nota("F", pauta=1) in depois and _nota("D") in depois
    assert co.corrigir_mxl(antes, [_c()]) == co.corrigir_mxl(antes, [_c()])


def test_nota_que_nao_esta_la_para_a_montagem():
    ja_certa = _mxl(_nota("F", alter="<alter>1</alter>") * 2)
    with pytest.raises(ValueError, match="achei 0"):
        co.corrigir_mxl(ja_certa, [_c()])
    with pytest.raises(ValueError, match="achei 0"):
        co.corrigir_mxl(ja_certa, [_c(compasso="99")])


def test_nome_errado_na_fonte_falha():
    c = {"h": [_c(campo="song", de="A", para="B")]}
    obras = [{"hash": "h", "song": "A"}, {"hash": "x", "song": "A"}]
    assert co.corrigir_nomes(obras, c) == 1
    assert [o["song"] for o in obras] == ["B", "A"]
    with pytest.raises(ValueError, match="esperado o nome"):
        co.corrigir_nomes(obras, c)


def test_o_csv_do_projeto_e_valido():
    assert co.ler()
