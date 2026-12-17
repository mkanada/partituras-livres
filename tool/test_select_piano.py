"""Testes do passo 06 (pytest): tool/select_piano.py com MXL sintéticos.

Os últimos testes conferem piano.csv real em dist/ e são pulados se ele não existir.
Rodar com: pytest tool/
"""

import csv
import io
import zipfile
import zlib
from pathlib import Path

import pytest

import select_piano as sp

RAIZ = Path(__file__).resolve().parent.parent
CONTAINER = (
    '<?xml version="1.0"?><container><rootfiles>'
    '<rootfile full-path="obra.xml" media-type="application/vnd.recordare.musicxml+xml"/>'
    "</rootfiles></container>"
)


def nota(altura=True, pauta=None, letra=False):
    """Nota com altura (ou pausa) e, opcionalmente, pauta e letra."""
    corpo = "<pitch><step>C</step><octave>4</octave></pitch>" if altura else "<rest/>"
    if pauta is not None:
        corpo += f"<staff>{pauta}</staff>"
    if letra:
        corpo += "<lyric><text>la</text></lyric>"
    return f"<note>{corpo}<duration>1</duration></note>"


def parte(pid="P1", pautas=2, notas=()):
    atributos = f"<attributes><divisions>1</divisions><staves>{pautas}</staves></attributes>"
    return (
        f'<part id="{pid}"><measure number="1">{atributos}'
        + "".join(notas)
        + "</measure></part>"
    )


def partitura(*partes, nome="x"):
    lista = "".join(
        f'<score-part id="{p}"><part-name>{nome}</part-name></score-part>'
        for p in _ids(partes)
    )
    return (
        '<?xml version="1.0"?><score-partwise version="3.1">'
        f"<part-list>{lista}</part-list>{''.join(partes)}</score-partwise>"
    )


def _ids(partes):
    import re
    return re.findall(r'<part id="([^"]+)"', "".join(partes))


def piano_xml(n_pauta2=10):
    notas = [_claves()] + [nota(pauta=1) for _ in range(4)] + [nota(pauta=2) for _ in range(n_pauta2)]
    return partitura(parte(notas=notas))


def mxl(xml: str, container: bool = True) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as z:
        if container:
            z.writestr("META-INF/container.xml", CONTAINER)
        z.writestr("obra.xml", xml)
    return buf.getvalue()


# ---------------------------------------------------------------- filtro de pauta/notas

def test_piano_duas_pautas_com_notas_suficientes_passa():
    an = sp.analisa_xml(piano_xml(10).encode())
    assert sp.e_piano(an)


def test_limite_de_8_notas_na_pauta_2():
    assert sp.e_piano(sp.analisa_xml(piano_xml(8).encode()))
    assert not sp.e_piano(sp.analisa_xml(piano_xml(7).encode()))


def test_pausas_na_pauta_2_nao_contam():
    notas = [nota(altura=False, pauta=2) for _ in range(20)] + [nota(pauta=2) for _ in range(7)]
    an = sp.analisa_xml(partitura(parte(notas=notas)).encode())
    assert an.partes[0].notas_pauta2 == 7
    assert not sp.e_piano(an)


def test_nota_sem_staff_e_da_pauta_1():
    notas = [nota(pauta=None) for _ in range(12)]
    an = sp.analisa_xml(partitura(parte(notas=notas)).encode())
    assert an.partes[0].notas_pauta2 == 0
    assert not sp.e_piano(an)


def _claves(sol_fa=True, pauta2="F"):
    sinal1 = "G" if sol_fa else "F"
    return (
        f'<clef number="1"><sign>{sinal1}</sign><line>2</line></clef>'
        f'<clef number="2"><sign>{pauta2}</sign><line>4</line></clef>'
    )


def test_hino_grand_piano_fica_fora():
    notas = [nota(pauta=2) for _ in range(9)]
    hino = partitura(parte(notas=[_claves()] + notas), nome="Grand Piano")
    an = sp.analisa_xml(hino.encode())
    assert an.nome_parte == "Grand Piano"
    assert sp.e_hino(an)
    assert sp.tem_claves_de_piano(an)
    assert not sp.e_piano(an)


def test_piano_comum_nao_e_hino():
    notas = [nota(pauta=2) for _ in range(9)]
    an = sp.analisa_xml(partitura(parte(notas=[_claves()] + notas), nome="Piano").encode())
    assert not sp.e_hino(an)
    assert sp.e_piano(an)


def test_claves_de_piano_sao_exigidas():
    notas = [nota(pauta=2) for _ in range(9)]
    certo = partitura(parte(notas=[_claves()] + notas))
    assert sp.e_piano(sp.analisa_xml(certo.encode()))
    dois_sol = partitura(parte(notas=[_claves(pauta2="G")] + notas))
    an = sp.analisa_xml(dois_sol.encode())
    assert sp.e_estrutura_piano(an)
    assert not sp.tem_claves_de_piano(an)
    assert not sp.e_piano(an)


def test_sem_claves_nao_e_piano():
    notas = [nota(pauta=2) for _ in range(9)]
    an = sp.analisa_xml(partitura(parte(notas=notas)).encode())
    assert not sp.e_piano(an)


def test_uma_pauta_e_recusada():
    notas = [nota(pauta=1) for _ in range(20)]
    an = sp.analisa_xml(partitura(parte(pautas=1, notas=notas)).encode())
    assert not sp.e_piano(an)


def test_duas_partes_com_pauta_dupla_ficam_fora_e_sao_contadas():
    notas = [nota(pauta=2) for _ in range(20)]
    xml = partitura(parte("P1", pautas=1, notas=[nota()]), parte("P2", pautas=2, notas=notas))
    an = sp.analisa_xml(xml.encode())
    assert len(an.partes) == 2
    assert not sp.e_piano(an)
    assert sp.tem_pauta_dupla_em_varias_partes(an)


def test_uma_parte_nao_conta_como_duas_partes():
    an = sp.analisa_xml(piano_xml().encode())
    assert not sp.tem_pauta_dupla_em_varias_partes(an)


def test_partitura_timewise_e_lida_como_uma_parte():
    medidas = []
    for n in (1, 2):
        notas = [nota(pauta=1) for _ in range(3)] + [nota(pauta=2) for _ in range(9)]
        medidas.append(
            f'<measure number="{n}">'
            '<part id="P1"><attributes><staves>2</staves></attributes>'
            + (_claves() if n == 1 else "") + "".join(notas) + "</part>"
            "</measure>"
        )
    xml = (
        '<score-timewise version="3.1"><part-list>'
        '<score-part id="P1"><part-name>x</part-name></score-part></part-list>'
        + "".join(medidas)
        + "</score-timewise>"
    )
    an = sp.analisa_xml(xml.encode())
    assert len(an.partes) == 1
    assert an.partes[0].pautas == 2
    assert an.partes[0].notas_pauta2 == 18
    assert sp.e_piano(an)


# ---------------------------------------------------------------- letra, cifra, container

def test_letra_e_cifra_sao_detectadas():
    notas = [nota(pauta=2, letra=True) for _ in range(9)]
    xml = partitura(parte(notas=notas + ["<harmony><root><root-step>C</root-step></root></harmony>"]))
    an = sp.analisa_xml(xml.encode())
    assert an.letra
    assert an.cifra


def test_sem_letra_nem_cifra():
    an = sp.analisa_xml(piano_xml().encode())
    assert not an.letra
    assert not an.cifra


def test_mxl_sem_container_usa_o_primeiro_xml():
    assert sp.xml_do_mxl(mxl(piano_xml(), container=False)).startswith(b"<?xml")


def test_mxl_com_rootfile_do_container():
    assert sp.xml_do_mxl(mxl(piano_xml())).startswith(b"<?xml")


def test_mxl_sem_partitura_levanta_erro():
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("leia.txt", "nada")
    with pytest.raises(ValueError):
        sp.xml_do_mxl(buf.getvalue())


# ---------------------------------------------------------------- CSV: trilhas e compassos

@pytest.mark.parametrize("tracks", ["0", "0-0", "0-0-0", "0-0-0-0-0"])
def test_so_programa_piano_aceita(tracks):
    assert sp.so_programa_piano(tracks)


@pytest.mark.parametrize("tracks", ["0-52", "19", "52-52-52-52", "0-91", "NA", ""])
def test_so_programa_piano_recusa(tracks):
    assert not sp.so_programa_piano(tracks)


@pytest.mark.parametrize("n, esperado", [
    (0, False), (3, False), (4, True), (100, True), (200, True), (201, False),
])
def test_compassos(n, esperado):
    assert sp.compassos_validos(n) is esperado


def test_compassos_sao_os_measure_do_mxl():
    notas = [nota(pauta=2) for _ in range(9)]
    corpo = "".join(
        f'<measure number="{n}"><attributes><staves>2</staves></attributes>'
        + "".join(notas) + "</measure>"
        for n in (1, 2, 3)
    )
    xml = partitura(f'<part id="P1">{corpo}</part>')
    an = sp.analisa_xml(xml.encode())
    assert an.partes[0].medidas == 3


def test_compassos_timewise_contam_os_measure_do_topo():
    corpo = "".join(
        f'<measure number="{n}"><part id="P1"><attributes><staves>2</staves></attributes>'
        + "".join(nota(pauta=2) for _ in range(9)) + "</part></measure>"
        for n in (1, 2, 3, 4)
    )
    xml = (
        '<score-timewise version="3.1"><part-list>'
        '<score-part id="P1"><part-name>x</part-name></score-part></part-list>'
        + corpo + "</score-timewise>"
    )
    an = sp.analisa_xml(xml.encode())
    assert an.partes[0].medidas == 4


# ---------------------------------------------------------------- leitura por fatia

def test_fatia_confere_crc_e_analisa(tmp_path):
    dados = mxl(piano_xml(10))
    fatia = tmp_path / "mxl-000.zip"
    fatia.write_bytes(b"\x00" * 50 + dados + b"\x00" * 20)
    tarefa = (str(fatia), [("Qmok", 50, len(dados), zlib.crc32(dados)), ("Qmmau", 50, len(dados), 123)])
    resultados = {h: (an, erro) for h, an, erro in sp._analisa_fatia(tarefa)}
    an, erro = resultados["Qmok"]
    assert erro is None and sp.e_piano(an)
    assert resultados["Qmmau"][0] is None
    assert "CRC-32" in resultados["Qmmau"][1]


def test_fatia_com_mxl_quebrado_vira_erro(tmp_path):
    lixo = b"isto nao e um zip"
    fatia = tmp_path / "mxl-000.zip"
    fatia.write_bytes(lixo)
    tarefa = (str(fatia), [("Qmlixo", 0, len(lixo), zlib.crc32(lixo))])
    (h, an, erro), = sp._analisa_fatia(tarefa)
    assert an is None
    assert erro is not None


def test_resumo_pautas_clave_e_altura(tmp_path):
    notas = [nota(pauta=1) for _ in range(4)] + [nota(pauta=2) for _ in range(9)]
    xml = (
        '<score-partwise version="3.1"><part-list><score-part id="P1"><part-name>x</part-name>'
        "</score-part></part-list>"
        '<part id="P1"><measure number="1"><attributes><staves>2</staves>'
        '<clef number="1"><sign>G</sign><line>2</line></clef>'
        '<clef number="2"><sign>F</sign><line>4</line></clef></attributes>'
        + "".join(notas)
        + "</measure></part></score-partwise>"
    )
    r = sp.resumo_pautas(xml.encode())
    assert r["clave_pauta1"] == "G"
    assert r["clave_pauta2"] == "F"
    assert r["altura_media_pauta1"] == r["altura_media_pauta2"] == 48.0


# ---------------------------------------------------------------- piano.csv real

PIANO = RAIZ / "dist" / "piano.csv"


@pytest.mark.skipif(not PIANO.exists(), reason="dist/piano.csv não gerado (passo 06)")
def test_piano_csv_real_tem_colunas_e_valores_validos():
    with open(PIANO, newline="", encoding="utf-8") as f:
        linhas = list(csv.DictReader(f))
    assert linhas, "piano.csv vazio"
    assert list(linhas[0].keys()) == sp.COLUNAS_PIANO
    hashes = [l["hash"] for l in linhas]
    assert len(set(hashes)) == len(hashes)
    for l in linhas:
        assert l["dedup"] in ("0", "1")
        assert l["letra"] in ("0", "1")
        assert l["cifra"] in ("0", "1")
        assert sp.MIN_COMPASSOS <= int(l["compassos"]) <= sp.MAX_COMPASSOS
        assert int(l["notas_pauta2"]) >= sp.MIN_NOTAS_PAUTA2
