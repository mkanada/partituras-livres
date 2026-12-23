"""tool/nifc.py: limpeza do Humdrum, leitores, fidelidade, títulos e edições."""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET
from fractions import Fraction
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nifc  # noqa: E402

F = Fraction
KERN = "\n".join([
    "!!!COM: Chopin, Fryderyk",
    "**kern\t**kern",
    "*part2\t*part1",
    "*staff2\t*staff1",
    "*clefF4\t*clefG2",
    "=1\t=1",
    "4C\t8cc#L",
    ".\t8ddJ",
    "*\t*^",
    "4E 4G\t4ee\t8r",
    ".\t.\t8f^>-",
    "*\t*v\t*v",
    "=2\t=2",
    "2C\t12c",
    ".\t12d",
    ".\t12e",
    ".\t8qf",
    ".\t4.g",
    "==\t==",
    "*-\t*-",
])


def test_notas_do_kern_tempo_vozes_acorde_e_apojatura():
    a, b = nifc.notas_do_kern(KERN)
    assert sorted(a) == sorted([
        (F(0), 48, F(1), 2), (F(0), 73, F(1, 2), 1), (F(1, 2), 74, F(1, 2), 1),
        (F(1), 52, F(1), 2), (F(1), 55, F(1), 2), (F(1), 76, F(1), 1),
        (F(3, 2), 64, F(1, 2), 1),  # 8f^>-: o acento no meio não esconde o bemol
    ])
    assert (F(1), 65, F(0), 1) in b and (F(1), 67, F(3, 2), 1) in b


def test_limpar_kern_junta_as_pautas_e_tira_comentarios():
    texto = "\n".join([
        "!!!system-decoration: [(g1)]", "**kern\t**kern", "*part2\t*part1",
        "*>A\t*>A", "*tremolo\t*", "!\t!LO:TX:t=P:mixed beam:problem",
        "!LO:TX:a:t=dolce\t!", "4C\t4c", "*-\t*-"])
    limpo = nifc.limpar_kern(texto).splitlines()
    assert limpo == ["**kern\t**kern", "*part1\t*part1", "!LO:TX:a:t=dolce\t!", "4C\t4c",
                     "*-\t*-", "!!!system-decoration: {(s1,s2)}"]


def test_limpar_kern_aplica_a_correcao_dos_editores():
    texto = "**kern\t**kern\n!LO:SIC:v:s=16gg\t!LO:SIC:n=2:s=8c#:v\n16ffJJ\t8e 8c\n8a\t8a\n"
    linhas = nifc.limpar_kern(texto).splitlines()
    assert linhas[1] == "16ggJJ\t8e 8c#"  # a barra de ligação do original continua
    assert linhas[2] == "8a\t8a"  # a correção vale só para a nota seguinte


def _xml(corpo: str) -> bytes:
    return (f"<score-partwise><part id='P1'>{corpo}</part></score-partwise>").encode()


def _nota(passo, oitava, dur, voz=1, pauta=1, extra="", tipo="quarter"):
    return (f"<note>{extra}<pitch><step>{passo}</step><octave>{oitava}</octave></pitch>"
            f"<duration>{dur}</duration><voice>{voz}</voice><type>{tipo}</type>"
            f"<staff>{pauta}</staff></note>")


def test_notas_do_xml_acorde_e_backup():
    xml = _xml("<measure number='1'><attributes><divisions>2</divisions></attributes>"
               + _nota("C", 4, 2) + _nota("E", 4, 2, extra="<chord/>") + _nota("G", 4, 2)
               + "<backup><duration>4</duration></backup>" + _nota("C", 3, 4, 2, 2)
               + "</measure>")
    assert nifc.notas_do_xml(xml) == [[
        (F(0), 60, F(1), 1), (F(0), 64, F(1), 1), (F(1), 67, F(1), 1), (F(0), 48, F(2), 2)]]


def test_fidelidade_separa_altura_de_ritmo_e_alinha_compassos():
    a = [[(F(0), 60, F(1), 1), (F(1), 62, F(1), 1)], [(F(0), 64, F(2), 1)]]
    assert nifc.fidelidade(a, a) == (1.0, 1.0)
    outro_ritmo = [[(F(0), 60, F(1), 1), (F(1), 62, F(1, 2), 1)], a[1]]
    alturas, ritmo = nifc.fidelidade(a, outro_ritmo)
    assert alturas == 1.0 and ritmo < 0.7
    alturas, _ = nifc.fidelidade(a, [[(F(0), 99, F(1), 1)], *a])  # um compasso a mais
    assert 0.8 < alturas < 1.0


def test_arrumar_xml_metronomo_acima_e_sem_italico():
    xml = _xml("<measure number='1'><direction><direction-type><words font-weight='bold'>"
               "Larghetto. \ue1d5 = 40.</words></direction-type></direction></measure>")
    d = ET.fromstring(nifc.arrumar_xml(xml)).find(".//direction")
    assert d.get("placement") == "above"
    assert d.find(".//words").text == "Larghetto."
    assert d.find(".//words").get("font-style") == "normal"
    assert (d.findtext(".//beat-unit"), d.findtext(".//per-minute")) == ("quarter", "40")


def test_arrumar_xml_hastes_por_voz_so_com_duas_vozes():
    duas = _xml("<measure number='1'>" + _nota("C", 5, 1) + "<backup><duration>1</duration>"
                "</backup>" + _nota("E", 4, 1, 2) + "</measure>")
    assert [s.text for s in ET.fromstring(nifc.arrumar_xml(duas)).iter("stem")] == ["up", "down"]
    uma = _xml("<measure number='1'>" + _nota("C", 5, 1) + "</measure>")
    assert not list(ET.fromstring(nifc.arrumar_xml(uma)).iter("stem"))


def test_titulos():
    t = "!!!rism-title: Mazurka in E minor op.  17, no. 2\n"
    assert nifc.titulo_chopin("017-1-BH-002", t) == ("Mazurka in E minor, Op. 17, No. 2", True)
    t = "!!!rism-title: Sonata in B minor op. 58\n"
    assert nifc.titulo_chopin("058-1a-MEIj-003", t)[0] == "Sonata in B minor, Op. 58 (III)"
    t = "!!!AGN: Mazurka\n!!!OTL: Mazurka No. 3.\n**kern\t**kern\n*k[f#]\t*k[f#]\n*G:\t*G:\n"
    assert nifc.titulo_chopin("067-1-Sam-003", t) == ("Mazurka in G major, Op. 67, No. 3", False)
    assert nifc.titulo_polones("!!!GTL: Exercices\n!!!OTL: Preludium | G-dur\n") == \
        "Exercices: Preludium G-dur"
    assert nifc.nome_direto("Szymanowska, Maria") == "Maria Szymanowska"
    assert nifc.nome_direto("Anonim") == "Anonymous"


def test_titulo_com_rotulo_de_outra_peca():
    t = "!!!AGN: Etude\n!!!OTL: Etude N. 11.\n!!!rism-title: Etude in C minor op. 10, no. 12\n*c:\n"
    assert nifc.titulo_chopin("010-1b-Sm-011", t) == ("Etude in C minor, Op. 10, No. 11", False)
    linhas = [
        {"colecao": "chopin", "titulo": "Etude in C minor, Op. 10, No. 11", "rism": 0},
        {"colecao": "chopin", "titulo": "Etude in E-flat major, Op. 10, No. 11", "rism": 1}]
    nifc.corrigir_rotulos(linhas)
    assert linhas[0]["titulo"] == "Etude in E-flat major, Op. 10, No. 11"
    # o tom escrito no arquivo é o do começo, não o da obra: vale o do RISM
    t = "!!!rism-title: Polonaise in E-flat major op. 22\n*G:\n"
    assert nifc.titulo_chopin("022-1a-BH", t)[0] == "Polonaise in E-flat major, Op. 22"


def test_trechos_ignora_escalas():
    escala = [[(F(i), 60 + i, F(1), 1) for i in range(40)]]
    assert nifc.trechos(escala) == set()
    salto = [[(F(i), 60 + (i * 5) % 13, F(1), 1) for i in range(40)]]
    assert nifc.trechos(salto)


def test_selecao_tira_parte_de_piano_e_letra():
    duas = "**kern\t**kern\n*Ipiano\t*Ipiano\n"
    assert nifc.motivo_da_selecao("chopin", "017-1-BH-002", duas) == ""
    assert "outros instrumentos" in nifc.motivo_da_selecao("chopin", "011-1ax-KI-002", duas)
    assert nifc.motivo_da_selecao("polish", "x", duas) == ""
    assert nifc.motivo_da_selecao("polish", "x", "**kern\t**kern\n*Isoprn\t*Ibass\n") != ""
    assert nifc.motivo_da_selecao("polish", "x", "**kern\t**text\t**kern\n*Ipiano\t*\t*\n") != ""


def _r(id_, trechos, notas=100, comp="Chopin"):
    return {"id": id_, "colecao": "chopin", "compositor": comp, "notas": notas, "_t": trechos}


def test_agrupar_edicoes_por_conteudo_e_tamanho():
    a, b = set(range(50)), set(range(5, 55))
    g = nifc.agrupar_edicoes([_r("a", a), _r("b", b), _r("c", set(range(900, 950))),
                              _r("longa", a | set(range(100, 300)), 400)])
    assert [[r["id"] for r in x] for x in g] == [["a", "b"], ["c"], ["longa"]]


def test_agrupar_edicoes_pelo_opus_e_numero():
    a, b = _r("a", set(range(50))), _r("b", set(range(500, 550)), 300)
    a["titulo"] = b["titulo"] = "Prelude in F-sharp minor, Op. 28, No. 8"
    assert len(nifc.agrupar_edicoes([a, b])) == 1
    a["titulo"] = b["titulo"] = "Mazurka in A-flat major, Op. 41, No. 3"
    assert len(nifc.agrupar_edicoes([a, b])) == 2  # as edições do Op. 41 têm ordens diferentes


def test_mxl_tem_bytes_iguais_a_cada_vez(tmp_path):
    nifc.gravar_mxl(tmp_path / "a.mxl", b"<x/>")
    nifc.gravar_mxl(tmp_path / "b.mxl", b"<x/>")
    assert (tmp_path / "a.mxl").read_bytes() == (tmp_path / "b.mxl").read_bytes()
