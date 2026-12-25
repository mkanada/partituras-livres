"""Testes do passo 19 (pytest): tool/mutopia.py, só o que não precisa de rede nem de LilyPond.

O último teste converte uma peça de verdade (LilyPond dentro do bwrap) e é pulado se o
`../ly2mxml` ou o `bwrap` não existirem.
Rodar com: pytest tool/test_mutopia.py
"""

import csv
import io
import json
import shutil
import zipfile
from argparse import Namespace
from pathlib import Path

import pytest

import mutopia as mu

RAIZ = Path(__file__).resolve().parent.parent
LY2MXML = RAIZ.parent / "ly2mxml"


def bloco(pid="42", instr="for Piano", lic="Public Domain", titulo="Menuet & Trio"):
    celulas = [titulo, "by J. Bach (1685&ndash;1750)", "BWV 1", "x", instr, "1722", "Baroque",
               "", "Edição &amp; revisão", lic, "x", "2006/12/22"]
    tds = "".join(f"<td>{c}</td>" for c in celulas)
    return ('<table class="table-bordered result-table"><tr>' + tds + "</tr>"
            f'<a href="/cgibin/piece-info.cgi?id={pid}">info</a>'
            f'<a href="https://www.mutopiaproject.org/ftp/BachJS/BWV1/m/m.ly">ly</a>'
            f'<a href="https://www.mutopiaproject.org/ftp/BachJS/BWV1/m/m.mid">mid</a>'
            f'<a href="https://www.mutopiaproject.org/ftp/BachJS/BWV1/m/">pasta</a></table>')


def test_ler_pagina():
    pecas = mu.ler_pagina("<html>" + bloco("42") + bloco("43", instr="for Piano Duet"))
    assert [p["id"] for p in pecas] == ["42", "43"]
    p = pecas[0]
    assert p["titulo"] == "Menuet & Trio"
    assert p["fonte"] == "Edição & revisão"
    assert p["licenca"] == "Public Domain"
    assert p["links"] == ["https://www.mutopiaproject.org/ftp/BachJS/BWV1/m/m.ly",
                          "https://www.mutopiaproject.org/ftp/BachJS/BWV1/m/"]  # sem o .mid


def test_ler_pagina_ignora_o_que_nao_e_peca():
    assert mu.ler_pagina("<html>nada</html>") == []
    assert mu.ler_pagina('<table class="table-bordered result-table"><td>só uma</td></table>') == []


def args_de(tmp_path, **kw):
    base = dict(trabalho=tmp_path, ids=None, licenca=None, limite=None)
    return Namespace(**{**base, **kw})


def test_escolher_filtra_licenca_ids_e_limite(tmp_path):
    lista = [
        {"id": "3", "licenca": "Public Domain"},
        {"id": "1", "licenca": "Creative Commons Attribution 4.0"},
        {"id": "2", "licenca": "Public Domain"},
        {"id": "10", "licenca": "Public Domain"},
    ]
    (tmp_path / "lista.json").write_text(json.dumps(lista))
    ids = lambda **kw: [p["id"] for p in mu.escolher(args_de(tmp_path, **kw))]
    assert ids() == ["2", "3", "10"]                      # padrão: só domínio público, por número
    assert ids(licenca=["tudo"]) == ["1", "2", "3", "10"]
    assert ids(licenca=["Attribution"]) == ["1"]
    assert ids(ids=["10", "3"]) == ["3", "10"]
    assert ids(limite=2) == ["2", "3"]


def test_escolher_sem_lista_para(tmp_path):
    with pytest.raises(SystemExit):
        mu.escolher(args_de(tmp_path))


def zip_de(arquivos: dict) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        for nome, dados in arquivos.items():
            z.writestr(nome, dados)
    return buf.getvalue()


def test_extrair_zip_so_ly_e_nunca_fora_da_pasta(tmp_path):
    destino = tmp_path / "f"
    destino.mkdir()
    dados = zip_de({"a.ly": "x", "sub/b.ily": "y", "c.mid": "z", "../fora.ly": "mau",
                    "/abs.ly": "mau"})
    n = mu.extrair_zip(dados, destino)
    assert n == 2
    assert sorted(p.name for p in destino.rglob("*") if p.is_file()) == ["a.ly", "b.ily"]
    assert not (tmp_path / "fora.ly").exists()


def test_extrair_zip_recusa_arquivo_enorme(tmp_path, monkeypatch):
    monkeypatch.setattr(mu, "MAX_ARQUIVO", 10)
    assert mu.extrair_zip(zip_de({"a.ly": "x" * 100}), tmp_path) == 0


def test_principais_ignora_os_incluidos(tmp_path):
    (tmp_path / "hub.ly").write_text('\\include "left.ly"\n\\include "right.ly"\n\\score{}')
    (tmp_path / "left.ly").write_text("a")
    (tmp_path / "right.ly").write_text("b")
    assert [p.name for p in mu.principais(tmp_path)] == ["hub.ly"]


def test_principais_com_duas_pecas_e_sem_nenhuma_principal(tmp_path):
    (tmp_path / "fuga.ly").write_text("x")
    (tmp_path / "prelude.ly").write_text("y")
    assert [p.name for p in mu.principais(tmp_path)] == ["fuga.ly", "prelude.ly"]
    (tmp_path / "fuga.ly").write_text('\\include "prelude.ly"')
    (tmp_path / "prelude.ly").write_text('\\include "fuga.ly"')   # ciclo: usa todas
    assert len(mu.principais(tmp_path)) == 2


def test_empacotar_mxl(tmp_path):
    xml = tmp_path / "obra.musicxml"
    xml.write_text("<score-partwise/>")
    mxl = tmp_path / "obra.mxl"
    mu.empacotar_mxl(xml, mxl)
    with zipfile.ZipFile(mxl) as z:
        assert z.testzip() is None
        assert z.namelist() == ["META-INF/container.xml", "obra.musicxml"]
        assert 'full-path="obra.musicxml"' in z.read("META-INF/container.xml").decode()
        assert z.read("obra.musicxml") == b"<score-partwise/>"


def test_metadados_de_levam_licenca_e_origem():
    m = mu.metadados_de({"id": "897", "licenca": "Creative Commons Attribution 4.0"})
    assert m == {"colecao": "Mutopia Project", "colecao_id": "897",
                 "licenca": "Creative Commons Attribution 4.0",
                 "url": "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=897"}


def test_comando_isolado_sem_rede_e_disco_so_de_leitura(tmp_path):
    cmd = mu.comando_isolado(tmp_path / "s", tmp_path / "t", sem_isolamento=False)
    assert cmd[0] == "bwrap" and "--unshare-net" in cmd
    assert cmd[cmd.index("--ro-bind") + 1:cmd.index("--ro-bind") + 3] == ["/", "/"]
    assert mu.comando_isolado(tmp_path, tmp_path, sem_isolamento=True) == []


@pytest.mark.skipif(not shutil.which("bwrap") or not (LY2MXML / "ferramentas").exists()
                    or not (LY2MXML / "scripts" / "converter-uma.py").exists(),
                    reason="precisa de bwrap e do ../ly2mxml com LilyPond")
def test_converter_de_ponta_a_ponta(tmp_path):
    ly = ("""\\version "2.24.0"
\\header { title = "Teste" }
\\score { \\new PianoStaff << \\new Staff { \\clef treble c'4 d' e' f' g'1 }
  \\new Staff { \\clef bass c2 g, c1 } >> \\layout {} \\midi {} }
""")
    trab = tmp_path / "trab"
    (trab / "fontes" / "7").mkdir(parents=True)
    (trab / "fontes" / "7" / "teste.ly").write_text(ly)
    (trab / "lista.json").write_text(json.dumps([{
        "id": "7", "titulo": "Teste", "compositor": "x", "opus": "", "instrumento": "for Piano",
        "arranjador": "", "fonte": "", "licenca": "Public Domain", "links": []}]))
    dist = tmp_path / "dist"
    rc = mu.main(["converter", "--trabalho", str(trab), "--dist", str(dist),
                  "--ly2mxml", str(LY2MXML), "-j", "1"])
    assert rc == 0
    linhas = list(csv.DictReader(open(dist / "mutopia.csv", encoding="utf-8")))
    assert [l["id"] for l in linhas] == ["mutopia-7"]
    assert linhas[0]["status"] == "ok" and linhas[0]["licenca"] == "Public Domain"
    with zipfile.ZipFile(dist / "mutopia" / "mutopia-7.mxl") as z:
        xml = z.read("teste.musicxml").decode("utf-8")
    assert "<score-partwise" in xml
    assert 'name="collection-id">7<' in xml and "piece-info.cgi?id=7" in xml
    assert "Public Domain (http://creativecommons.org/licenses/publicdomain/)" in xml
    assert (dist / "mutopia" / "mutopia-7.mid").read_bytes()[:4] == b"MThd"
    # retomar: sem --refazer não converte de novo
    assert mu.main(["converter", "--trabalho", str(trab), "--dist", str(dist),
                    "--ly2mxml", str(LY2MXML)]) == 0


@pytest.mark.parametrize("rotulo", [
    "for Piano", "for Pianoforte", "for Harpsichord", "for Harpsichord,Clavichord",
    "for Harpsichord, Piano", "for Piano/Harpsichord/Clavichord", "for Piano, Orgue",
    "for Harpsichord, Organ, Piano",
])
def test_teclado_solo(rotulo):
    assert mu.teclado_solo(rotulo)


@pytest.mark.parametrize("rotulo", [
    "for Piano Duet", "for Voice and Piano", "for Piano, Violin", "for Flute and Harpsichord/Piano",
    "for Trumpet, Organ/Piano", "for Organ", "for Guitar", "",
])
def test_nao_e_teclado_solo(rotulo):
    assert not mu.teclado_solo(rotulo)


def test_lista_junta_as_listagens_de_teclado(tmp_path, monkeypatch):
    paginas = {"Piano": bloco("42"), "Harpsichord": bloco("43", instr="for Harpsichord"),
               "Clavichord": bloco("43", instr="for Harpsichord"),
               "Keyboard": bloco("44", instr="for Voice and Piano")}

    def abrir(url):
        nome = url.rsplit("=", 1)[-1]
        return ("<html>" + (paginas.get(nome, "") if "startat=0&" in url else "")).encode()

    monkeypatch.setattr(mu, "abrir", abrir)
    monkeypatch.setattr(mu.time, "sleep", lambda s: None)
    assert mu.main(["lista", "--trabalho", str(tmp_path)]) == 0
    lista = json.loads((tmp_path / "lista.json").read_text(encoding="utf-8"))
    assert [p["id"] for p in lista] == ["42", "43"]



def test_mxl_do_mesmo_xml_nao_muda_de_bytes(tmp_path):
    """O app baixa de novo a partitura salva quando o CRC muda."""
    xml = tmp_path / "a.musicxml"
    xml.write_text("<score-partwise/>")
    mxl, outro = tmp_path / "a.mxl", tmp_path / "b.mxl"
    mu.empacotar_mxl(xml, mxl)
    mu.empacotar_mxl(xml, outro)
    assert mxl.read_bytes() == outro.read_bytes()

    # um MXL antigo, empacotado com outra data, fica como está
    with zipfile.ZipFile(mxl, "w") as z:
        z.writestr("META-INF/container.xml", mu.CONTAINER.format(xml.name))
        z.writestr(xml.name, xml.read_text())
    antigo = mxl.read_bytes()
    mu.empacotar_mxl(xml, mxl)
    assert mxl.read_bytes() == antigo

    xml.write_text("<score-partwise version='4.0'/>")
    mu.empacotar_mxl(xml, mxl)
    with zipfile.ZipFile(mxl) as z:
        assert z.read(xml.name) == xml.read_bytes()
