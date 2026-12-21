"""Testes de tool/nomes_catalogo.py (passo 20): limpeza dos nomes do catálogo."""
import io
import zipfile

import pytest

import nomes_catalogo as nc


@pytest.mark.parametrize(
    "texto",
    ["Ð. ÐÐÐ¼ÐÑÐ¾ÐÐ", "ãããã¼", "åçéçæ²äº", "E. KaÄ¼va", "Ø¹ÙØÙØ ÙÙØªÙÙ"],
)
def test_reconhece_codificacao_quebrada(texto):
    assert nc.quebrado(texto)


@pytest.mark.parametrize(
    "texto",
    ["Antonín Dvořák", "Пётр Ильич Чайковский", "Béla Bartók", "Øyvind Nielsen",
     "Élisabeth Jacquet de La Guerre", "Ólafur Arnalds", "久石譲", "", None],
)
def test_nao_confunde_nome_certo_com_quebrado(texto):
    assert not nc.quebrado(texto)


@pytest.mark.parametrize(
    ("antes", "depois"),
    [
        ("Erik Satie (1866-1925)", "Erik Satie"),
        ("Erik Satie(18661925)", "Erik Satie"),
        ("Carl Czerny1791 - 1857", "Carl Czerny"),
        ("Carl Czerny Op. 299", "Carl Czerny"),
        ("Bartók Béla Sz. 107", "Bartók Béla"),
        ("Jean-Baptiste Duvernoy c. 1802 c. 1880", "Jean-Baptiste Duvernoy"),
        ("1871 HENRY EIKMEIER Op. 43.", "HENRY EIKMEIER"),
        ("By Toby Fox Arranged By Nickoli_dudyo", "Toby Fox"),
        ("Composed by: Griffin McelroyArranged by: Erinn McCloskey", "Griffin Mcelroy"),
        ("Béla BartókRevised and Arrangedby the Composer January 1945", "Béla Bartók"),
        ("DAGames (Arr. by Diamonsword13)", "DAGames"),
        ("Alice CooperArr: Anders Thue", "Alice Cooper"),
        ("Ed Kuhn https://musescore.com/user/1/scores/2 Transcribed from: Album", "Ed Kuhn"),
        ("Arr. LoisCovers", ""),
        ("Arrgt : S. Hermand", ""),
        ("Editor: Eduardo da Fonseca - Porto [ca. 1900]", ""),
        ("883 Arr.Emiliano Civettini", ""),
        ("2017.07.12", ""),
        (")I", ""),
        ("Composer", ""),
        ("Ð. ÐÐÐ¼ÐÑÐ¾ÐÐ", ""),
        ("Antonín Dvořák", "Antonín Dvořák"),
        ("Arrigo Boito", "Arrigo Boito"),
        ("Barry Manilow", "Barry Manilow"),
        ("C418", "C418"),
        ("5 Seconds of Summer", "5 Seconds of Summer"),
        ("Enzo D.", "Enzo D."),
        ("J. S. Bach", "J. S. Bach"),
    ],
)
def test_limpar_compositor(antes, depois):
    assert nc.limpar_compositor(antes) == depois


def test_juntar_variantes_fica_com_a_grafia_de_mais_obras():
    escolha = nc.juntar_variantes({"Scott Joplin": 5, "SCOTT JOPLIN": 2, "Chopin": 1})
    assert escolha["SCOTT JOPLIN"] == "Scott Joplin"
    assert escolha["Scott Joplin"] == "Scott Joplin"
    assert escolha["Chopin"] == "Chopin"


def test_juntar_variantes_no_empate_prefere_acentos_e_mistura():
    escolha = nc.juntar_variantes({"Bela Bartok": 1, "Béla Bartók": 1, "BÉLA BARTÓK": 1})
    assert set(escolha.values()) == {"Béla Bartók"}


def _mxl(xml: str) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("META-INF/container.xml", "<container/>")
        z.writestr("score.xml", xml)
    return buf.getvalue()


XML = """<score-partwise>
<work><work-title>Соната</work-title></work>
<identification><creator type="composer">Д. Чимароза</creator></identification>
<credit><credit-words>Обр. Зайцева</credit-words></credit>
</score-partwise>"""


def test_textos_do_mxl():
    t = nc.textos_do_mxl(_mxl(XML))
    assert t["compositor"] == ["Д. Чимароза"]
    assert t["titulo"][0] == "Соната"


def test_limpar_obras_recupera_do_mxl_e_junta():
    obras = [
        {"hash": "a", "composer": "Ð. ÐÐÐ¼ÐÑÐ¾ÐÐ", "song": "ÐÐ¾Ð½ÐÑÐ",
         "title": "ÐÐ¾Ð½ÐÑÐ", "artist": "ÐÐ¾Ñ"},
        {"hash": "b", "composer": "SCOTT JOPLIN (1868-1917)", "song": "Rag",
         "title": None, "artist": None},
        {"hash": "c", "composer": "Scott Joplin", "song": "Rag 2", "title": None, "artist": None},
        {"hash": "d", "composer": "Scott Joplin", "song": "Rag 3", "title": None, "artist": None},
    ]
    lidos = []

    def ler(h):
        lidos.append(h)
        return _mxl(XML)

    conta = nc.limpar_obras(obras, ler)
    assert lidos == ["a"]
    assert obras[0]["composer"] == "Д. Чимароза"
    assert obras[0]["song"] == "Соната"
    assert obras[0]["title"] == "Соната"
    assert obras[0]["artist"] is None
    assert [o["composer"] for o in obras[1:]] == ["Scott Joplin"] * 3
    assert conta["quebradas"] == 1


def test_limpar_obras_sem_mxl_usa_o_hash_no_titulo():
    obras = [{"hash": "Qm1234567890abc", "composer": "x", "song": "åçéçæ²äº",
              "title": None, "artist": None}]
    nc.limpar_obras(obras, lambda h: None)
    assert obras[0]["song"] == "Qm1234567890"
    assert obras[0]["composer"] == ""
