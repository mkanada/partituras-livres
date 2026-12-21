"""Testes do passo 04 (pytest): tool/build_index.py com dados sintéticos.

Os últimos testes conferem o índice real em dist/ e são pulados se ele não existir.
"""

import csv
import gzip
import hashlib
import json
import sqlite3
import zipfile
from pathlib import Path

import pytest

import build_index as bi

CABECALHO = [
    "path",
    "mxl",
    "mid",
    "subset:no_license_conflict",
    "subset:deduplicated",
    "license",
    "song_name",
    "title",
    "composer_name",
    "artist_name",
    "genres",
    "n_tracks",
    "rating",
    "n_ratings",
    "n_views",
]


def _h(letra: str) -> str:
    """Hash de teste: 'Qm' + 44 letras (o mesmo formato do PDMX)."""
    return "Qm" + letra * 44


def _linha(h: str, **campos) -> dict:
    base = {
        "path": f"./data/1/11/{h}.json",
        "mxl": f"./mxl/1/11/{h}.mxl",
        "mid": f"./mid/1/11/{h}.mid",
        "subset:no_license_conflict": "True",
        "subset:deduplicated": "True",
        "license": "publicdomain",
        "song_name": "NA",
        "title": "NA",
        "composer_name": "NA",
        "artist_name": "NA",
        "genres": "classical",
        "n_tracks": "2",
        "rating": "4.5",
        "n_ratings": "3",
        "n_views": "97",
    }
    base.update(campos)
    return base


def _escrever_csv(path: Path, linhas: list[dict]) -> None:
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=CABECALHO)
        w.writeheader()
        w.writerows(linhas)


def _escrever_entries(path: Path, linhas: list[tuple]) -> None:
    """linhas: (hash, kind, shard, data_offset, size, crc32)."""
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["hash", "kind", "shard", "data_offset", "size", "crc32"])
        w.writerows(linhas)


@pytest.fixture
def entrada(tmp_path):
    """PDMX.csv e dist/ com 5 obras:
    A: MXL na fatia 0 e MIDI, nome de compositor, título com acento.
    B: sem song_name (cai no título, cirílico), compositor NA, MXL na fatia 1.
    C: só MIDI; sem song_name nem título (cai no hash).
    D: sem MXL nem MIDI: fica de fora.
    E: fora do filtro D1: fica de fora.
    """
    src = tmp_path / "src"
    out = tmp_path / "dist"
    src.mkdir()
    out.mkdir()
    a, b, c, d, e = _h("A"), _h("B"), _h("C"), _h("D"), _h("E")
    _escrever_csv(
        src / "PDMX.csv",
        [
            _linha(
                a,
                song_name="Ave Maria",
                title="Ave Maria - Dvořák",
                composer_name="Antonín Dvořák",
                artist_name="Antonín Dvořák",
                n_tracks="2",
                rating="4.5",
            ),
            _linha(
                b,
                title="Чайковский - Вальс",
                **{"subset:deduplicated": "False"},
            ),
            _linha(c, mxl="NA", **{"subset:deduplicated": "False"}),
            _linha(d, mxl="NA", mid="NA"),
            _linha(e, **{"subset:no_license_conflict": "False"}),
        ],
    )
    _escrever_entries(
        out / "entries.csv",
        [
            (a, "mxl", "mxl-000.zip", 100, 3000, 123),
            (a, "mid", "mid-000.zip", 4000, 500, 456),
            (b, "mxl", "mxl-001.zip", 30, 800, 789),
            (b, "mid", "mid-000.zip", 9000, 60, 1011),
            (c, "mid", "mid-000.zip", 9600, 70, 1213),
        ],
    )
    for nome in ("mxl-000.zip", "mxl-001.zip", "mid-000.zip"):
        (out / nome).write_bytes(b"")
    return src, out


def _banco(out: Path) -> sqlite3.Connection:
    con = sqlite3.connect(out / "index.sqlite")
    con.row_factory = sqlite3.Row
    return con


def _rodar(src: Path, out: Path, *extra: str) -> int:
    return bi.main(["--src", str(src), "--out", str(out), *extra])


def test_obras_do_pdmx_saem_com_origem_pdmx_e_sem_credito(entrada):
    src, out = entrada
    assert _rodar(src, out) == 0
    con = _banco(out)
    linhas = con.execute("SELECT source, source_url, attribution FROM works").fetchall()
    assert linhas
    assert all(l["source"] == "PDMX" for l in linhas)
    assert all(l["source_url"] is None and l["attribution"] is None for l in linhas)
    assert bi.SCHEMA_VERSION == "3"


def test_filtra_d1_e_deixa_de_fora_obras_sem_arquivo(entrada):
    src, out = entrada
    assert _rodar(src, out) == 0
    con = _banco(out)
    hashes = {r["hash"] for r in con.execute("SELECT hash FROM works")}
    assert hashes == {_h("A"), _h("B"), _h("C")}


def test_obra_com_um_tipo_so_tem_campos_do_outro_em_null(entrada):
    src, out = entrada
    _rodar(src, out)
    c = _banco(out).execute("SELECT * FROM works WHERE hash = ?", (_h("C"),)).fetchone()
    assert c["mxl_shard"] is None and c["mxl_off"] is None
    assert c["mxl_len"] is None and c["mxl_crc"] is None
    assert c["mid_shard"] == 0 and c["mid_off"] == 9600
    assert c["mid_len"] == 70 and c["mid_crc"] == 1213


def test_posicoes_e_fatias_vem_do_entries(entrada):
    src, out = entrada
    _rodar(src, out)
    a = _banco(out).execute("SELECT * FROM works WHERE hash = ?", (_h("A"),)).fetchone()
    assert (a["mxl_shard"], a["mxl_off"], a["mxl_len"], a["mxl_crc"]) == (0, 100, 3000, 123)
    assert (a["mid_shard"], a["mid_off"], a["mid_len"], a["mid_crc"]) == (0, 4000, 500, 456)
    b = _banco(out).execute("SELECT * FROM works WHERE hash = ?", (_h("B"),)).fetchone()
    assert b["mxl_shard"] == 1  # mxl-001.zip


def test_song_cai_no_titulo_e_depois_no_hash(entrada):
    src, out = entrada
    _rodar(src, out)
    con = _banco(out)
    songs = {r["hash"]: r["song"] for r in con.execute("SELECT hash, song FROM works")}
    assert songs[_h("A")] == "Ave Maria"
    assert songs[_h("B")] == "Чайковский - Вальс"
    assert songs[_h("C")] == _h("C")[:12]


def test_composer_na_vira_vazio_e_nao_entra_em_composers(entrada):
    src, out = entrada
    _rodar(src, out)
    con = _banco(out)
    assert con.execute("SELECT composer FROM works WHERE hash = ?", (_h("B"),)).fetchone()[0] == ""
    nomes = [r["name"] for r in con.execute("SELECT name FROM composers")]
    assert nomes == ["Antonín Dvořák"]


def test_contagem_de_composers_bate_com_as_obras(entrada):
    src, out = entrada
    _rodar(src, out)
    con = _banco(out)
    n = con.execute("SELECT n FROM composers WHERE name = 'Antonín Dvořák'").fetchone()[0]
    obras = con.execute(
        "SELECT count(*) FROM works WHERE composer = 'Antonín Dvořák'"
    ).fetchone()[0]
    assert n == obras == 1


def test_campos_numericos_dedup_e_na(entrada):
    src, out = entrada
    _rodar(src, out)
    con = _banco(out)
    a = con.execute("SELECT * FROM works WHERE hash = ?", (_h("A"),)).fetchone()
    assert (a["rating"], a["n_ratings"], a["n_views"]) == (4.5, 3, 97)
    assert "n_tracks" not in a.keys()  # passo 10: sempre 1 no piano, saiu
    assert a["level"] is None and a["level_why"] is None  # sem --niveis
    assert a["is_dedup"] == 1 and a["license"] == "publicdomain"
    assert a["genres"] == "classical"
    assert a["artist"] == "Antonín Dvořák"
    b = con.execute("SELECT * FROM works WHERE hash = ?", (_h("B"),)).fetchone()
    assert b["is_dedup"] == 0
    assert b["artist"] is None  # NA vira NULL
    assert b["title"] == "Чайковский - Вальс"


def test_fts_ignora_acentos_e_aceita_cirilico(entrada):
    src, out = entrada
    _rodar(src, out)
    con = _banco(out)

    def achar(termo: str) -> set[str]:
        sql = (
            "SELECT w.hash FROM works_fts JOIN works w ON w.id = works_fts.rowid "
            "WHERE works_fts MATCH ?"
        )
        return {r[0] for r in con.execute(sql, (termo,))}

    assert achar("dvorak") == {_h("A")}
    assert achar("dvořák") == {_h("A")}  # acento na consulta também é ignorado
    assert achar("antonin") == {_h("A")}  # acha pelo compositor
    assert achar("чайковский") == {_h("B")}
    assert achar("bach") == set()


def test_meta_tem_versao_contagens_e_credito(entrada):
    src, out = entrada
    _rodar(src, out, "--base-url", "http://localhost:8080/")
    meta = dict(_banco(out).execute("SELECT key, value FROM meta").fetchall())
    assert meta["dataset_version"] == "pdmx-v9-piano-3"
    assert meta["works"] == "3"
    assert meta["works_mxl"] == "2"
    assert meta["works_mid"] == "3"
    assert meta["composers"] == "1"
    assert "CC-BY 4.0" in meta["credit"]


def test_gz_e_manifest_batem_com_o_banco(entrada):
    src, out = entrada
    _rodar(src, out)
    banco = (out / "index.sqlite").read_bytes()
    gz = out / "index.sqlite.gz"
    assert gzip.decompress(gz.read_bytes()) == banco
    assert banco.startswith(b"SQLite format 3\x00")

    manifesto = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
    assert manifesto["dataset_version"] == "pdmx-v9-piano-3"
    assert manifesto["index"] == {
        "url": "index.sqlite.gz",
        "sha256": hashlib.sha256(gz.read_bytes()).hexdigest(),
        "size": gz.stat().st_size,
    }
    assert manifesto["base_urls"] == [bi.BASE_URL_PADRAO]
    assert manifesto["shards"] == {
        "mxl": ["mxl-000.zip", "mxl-001.zip"],
        "mid": ["mid-000.zip"],
    }
    assert manifesto["min_app_version"] == 1


def test_mesmo_dia_gera_os_mesmos_bytes(entrada):
    src, out = entrada
    _rodar(src, out)
    gz1 = (out / "index.sqlite.gz").read_bytes()
    man1 = (out / "manifest.json").read_bytes()
    _rodar(src, out)
    assert (out / "index.sqlite.gz").read_bytes() == gz1
    assert (out / "manifest.json").read_bytes() == man1


def test_hash_do_entries_fora_do_filtro_falha(entrada):
    src, out = entrada
    _escrever_entries(
        out / "entries.csv",
        [(_h("E"), "mxl", "mxl-000.zip", 0, 1, 0)],
    )
    with pytest.raises(ValueError, match="fora do filtro D1"):
        _rodar(src, out)


def test_entries_citando_fatia_inexistente_falha(entrada):
    src, out = entrada
    (out / "mxl-001.zip").unlink()
    with pytest.raises(ValueError, match="fatia inexistente"):
        _rodar(src, out)


def test_fatias_com_buraco_na_numeracao_falham(entrada):
    src, out = entrada
    (out / "mxl-002.zip").write_bytes(b"")  # 000 e 001 e 002, mas 001 sumiu
    (out / "mxl-001.zip").unlink()
    with pytest.raises(ValueError, match="fora de sequência"):
        _rodar(src, out)


def test_url_base_sem_barra_final_e_recusada(entrada):
    src, out = entrada
    with pytest.raises(SystemExit):
        _rodar(src, out, "--base-url", "https://exemplo.org/dados")


def test_ausencia_de_entries_pede_o_passo_03(tmp_path):
    src = tmp_path / "src"
    src.mkdir()
    (src / "PDMX.csv").write_text("x\n", encoding="utf-8")
    with pytest.raises(SystemExit):
        _rodar(src, tmp_path / "vazio")


def _escrever_niveis(path: Path, linhas: list[dict]) -> Path:
    path.write_text(
        "".join(json.dumps(l, ensure_ascii=False) + "\n" for l in linhas),
        encoding="utf-8",
    )
    return path


def _escrever_lista(path: Path, hashes: list[str]) -> Path:
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["hash", "title"])
        for h in hashes:
            w.writerow([h, "x"])
    return path


ESCADA = {
    "versao": {"escada": "7b79c68", "regra": 1, "percentil_carga": 0.9},
    "pesos": {"notas_s": 0.5},
    "salto": "salto_p75",
    "limites": {"abertura": False, "polifonia": False},
}


def test_lista_restringe_as_obras_e_a_contagem(entrada, tmp_path):
    src, out = entrada
    _escrever_entries(
        out / "entries.csv",
        [(_h("A"), "mxl", "mxl-000.zip", 100, 3000, 123),
         (_h("C"), "mid", "mid-000.zip", 9600, 70, 1213)],
    )
    lista = _escrever_lista(tmp_path / "piano.csv", [_h("A"), _h("C")])
    assert _rodar(src, out, "--lista", str(lista)) == 0
    con = _banco(out)
    assert {r[0] for r in con.execute("SELECT hash FROM works")} == {_h("A"), _h("C")}


def test_entries_fora_da_lista_falha(entrada, tmp_path):
    src, out = entrada  # entries tem A, B e C
    lista = _escrever_lista(tmp_path / "piano.csv", [_h("A"), _h("C")])
    with pytest.raises(ValueError, match="fora do filtro D1 e da lista"):
        _rodar(src, out, "--lista", str(lista))


def test_obra_da_lista_fora_do_filtro_falha(entrada, tmp_path):
    src, out = entrada
    lista = _escrever_lista(tmp_path / "piano.csv", [_h("A"), _h("E")])
    with pytest.raises(ValueError, match="lista fora do filtro D1"):
        _rodar(src, out, "--lista", str(lista))


def test_niveis_vao_para_level_e_level_why(entrada, tmp_path):
    src, out = entrada
    niveis = _escrever_niveis(
        tmp_path / "niveis.jsonl",
        [
            {"hash": _h("A"), "ok": True, "nivel": 46,
             "codigos": ["triplet", "load:leaps"], "versao": "escada x · regra 1"},
            {"hash": _h("B"), "ok": True, "nivel": 1, "codigos": [],
             "versao": "escada x · regra 1"},
            {"hash": _h("C"), "ok": False},
        ],
    )
    escada = tmp_path / "escada.json"
    escada.write_text(json.dumps(ESCADA), encoding="utf-8")
    _rodar(src, out, "--niveis", str(niveis), "--escada", str(escada))
    con = _banco(out)
    nivel = {r["hash"]: (r["level"], r["level_why"])
             for r in con.execute("SELECT hash, level, level_why FROM works")}
    assert nivel[_h("A")] == (46, "triplet,load:leaps")
    assert nivel[_h("B")] == (1, None)
    assert nivel[_h("C")] == (None, None)  # não medida: NULL
    meta = dict(con.execute("SELECT key, value FROM meta").fetchall())
    assert meta["works_level"] == "2"
    assert meta["level_version"] == "escada x · regra 1"
    assert meta["level_rule"] == "1" and meta["level_ladder"] == "7b79c68"
    assert json.loads(meta["level_params"])["salto"] == "salto_p75"
    assert meta["level_criterion"].startswith("D16")
    planos = " ".join(r[3] for r in con.execute(
        "EXPLAIN QUERY PLAN SELECT song FROM works WHERE level BETWEEN 40 AND 50 "
        "ORDER BY level, song"))
    assert "idx_works_level" in planos


def test_niveis_de_regras_diferentes_falham(entrada, tmp_path):
    src, out = entrada
    niveis = _escrever_niveis(
        tmp_path / "niveis.jsonl",
        [{"hash": _h("A"), "ok": True, "nivel": 4, "versao": "regra 1"},
         {"hash": _h("B"), "ok": True, "nivel": 5, "versao": "regra 2"}],
    )
    with pytest.raises(ValueError, match="regras diferentes"):
        _rodar(src, out, "--niveis", str(niveis))


def test_nivel_fora_de_1_a_100_falha(entrada, tmp_path):
    src, out = entrada
    niveis = _escrever_niveis(
        tmp_path / "niveis.jsonl", [{"hash": _h("A"), "ok": True, "nivel": 101}]
    )
    with pytest.raises(ValueError, match="fora de 1 a 100"):
        _rodar(src, out, "--niveis", str(niveis))


def test_escada_sem_niveis_e_recusada(entrada, tmp_path):
    src, out = entrada
    escada = tmp_path / "escada.json"
    escada.write_text(json.dumps(ESCADA), encoding="utf-8")
    with pytest.raises(SystemExit):
        _rodar(src, out, "--escada", str(escada))


# Testes sobre o índice real (passo 10), pulados se dist/ não existir.
REAL = Path(__file__).resolve().parent.parent / "dist" / "index.sqlite"
PIANO = REAL.parent / "piano.csv"
real = pytest.mark.skipif(not REAL.exists(), reason="dist/index.sqlite não gerado")


@real
def test_indice_real_tem_so_as_obras_de_piano():
    con = sqlite3.connect(REAL)
    with open(PIANO, newline="", encoding="utf-8") as f:
        piano = {r["hash"] for r in csv.DictReader(f)}
    hashes = {h for (h,) in con.execute("SELECT hash FROM works WHERE source = 'PDMX'")}
    assert hashes == piano
    # as do Mutopia (passo 19) vêm de mutopia-piano.csv
    with open(PIANO.parent / "mutopia-piano.csv", newline="", encoding="utf-8") as f:
        mutopia = {r["hash"] for r in csv.DictReader(f)}
    assert {h for (h,) in con.execute("SELECT hash FROM works WHERE source != 'PDMX'")} == mutopia
    assert con.execute("SELECT count(*) FROM works WHERE mxl_shard IS NULL").fetchone()[0] == 0


@real
def test_indice_real_niveis_e_meta():
    con = sqlite3.connect(REAL)
    meta = dict(con.execute("SELECT key, value FROM meta").fetchall())
    assert meta["dataset_version"] == "pdmx-v9-piano-3"
    assert meta["schema_version"] == "3"
    assert meta["level_criterion"].startswith("D16")
    fora = con.execute(
        "SELECT count(*) FROM works WHERE level IS NOT NULL AND level NOT BETWEEN 1 AND 100"
    ).fetchone()[0]
    assert fora == 0
    com = con.execute("SELECT count(*) FROM works WHERE level IS NOT NULL").fetchone()[0]
    assert str(com) == meta["works_level"]
    assert com > 0.95 * int(meta["works"])
    sem_motivo = con.execute(
        "SELECT count(*) FROM works WHERE level IS NOT NULL AND level_why IS NULL"
    ).fetchone()[0]
    assert sem_motivo == 0


@real
def test_indice_real_compositores_batem_com_as_obras():
    con = sqlite3.connect(REAL)
    total_composers = con.execute("SELECT sum(n) FROM composers").fetchone()[0]
    com_nome = con.execute("SELECT count(*) FROM works WHERE composer <> ''").fetchone()[0]
    assert total_composers == com_nome
    assert con.execute("SELECT count(*) FROM composers WHERE name = ''").fetchone()[0] == 0


@real
def test_indice_real_busca_chopin_acha_obras_do_compositor():
    con = sqlite3.connect(REAL)
    achados = con.execute(
        "SELECT w.composer FROM works_fts JOIN works w ON w.id = works_fts.rowid "
        "WHERE works_fts MATCH 'chopin'"
    ).fetchall()
    assert len(achados) > 20


# Passo 19: campos de origem das peças do Mutopia (lidos do mutopia.csv e do MXL).


def _mxl(tmp_path: Path, rights: str | None) -> Path:
    """MXL mínimo: um .musicxml com o <rights type="attribution"> dado (ou sem ele)."""
    bloco = (
        f'<rights type="attribution">{rights}</rights>' if rights is not None else ""
    )
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<score-partwise version="4.0"><identification>'
        '<creator type="composer">Teste</creator>'
        '<rights type="license">Public Domain</rights>'
        f"{bloco}</identification></score-partwise>"
    )
    caminho = tmp_path / "peca.mxl"
    with zipfile.ZipFile(caminho, "w") as z:
        z.writestr("peca.musicxml", xml)
    return caminho


@pytest.mark.parametrize(
    "nome, codigo",
    [
        ("Public Domain", "publicdomain"),
        ("Creative Commons Attribution 3.0", "cc-by-3.0"),
        ("Creative Commons Attribution 2.5", "cc-by-2.5"),
        ("Creative Commons Attribution-ShareAlike 4.0", "cc-by-sa-4.0"),
        ("Creative Commons Attribution-ShareAlike 2.5", "cc-by-sa-2.5"),
    ],
)
def test_licencas_do_mutopia_viram_codigos_do_indice(nome, codigo):
    assert bi.codigo_licenca_mutopia(nome) == codigo


@pytest.mark.parametrize("nome", ["GNU GPL", "Creative Commons Attribution-NonCommercial 4.0", ""])
def test_licenca_desconhecida_do_mutopia_falha(nome):
    with pytest.raises(ValueError):
        bi.codigo_licenca_mutopia(nome)


def test_origem_mutopia_le_licenca_url_e_credito(tmp_path):
    mxl = _mxl(tmp_path, "Typeset in LilyPond by Fulano, published in the Mutopia Project.")
    linha = {
        "licenca": "Creative Commons Attribution-ShareAlike 4.0",
        "url": "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=5",
    }
    assert bi.origem_mutopia(linha, mxl) == {
        "license": "cc-by-sa-4.0",
        "source": "Mutopia Project",
        "source_url": "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=5",
        "attribution": "Typeset in LilyPond by Fulano, published in the Mutopia Project.",
    }


def test_mxl_do_mutopia_sem_credito_falha(tmp_path):
    mxl = _mxl(tmp_path, None)
    with pytest.raises(ValueError, match="sem crédito"):
        bi.credito_do_mxl(mxl)


def test_mxl_com_mais_de_um_musicxml_falha(tmp_path):
    caminho = tmp_path / "dois.mxl"
    with zipfile.ZipFile(caminho, "w") as z:
        z.writestr("a.musicxml", "<score-partwise/>")
        z.writestr("b.musicxml", "<score-partwise/>")
    with pytest.raises(ValueError, match="esperado um .musicxml"):
        bi.credito_do_mxl(caminho)


def test_ler_obras_mutopia(tmp_path):
    pasta = tmp_path / "dist"
    (pasta / "mutopia").mkdir(parents=True)
    _mxl(tmp_path, "Typeset by Fulano.").replace(pasta / "mutopia" / "mutopia-7.mxl")
    cab = ["id", "titulo", "compositor", "arranjador", "licenca", "url"]
    with open(pasta / "mutopia.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(cab)
        w.writerow(["mutopia-7", "Prélude 3", "by Frédéric Chopin (1810–1849)", "",
                    "Public Domain", "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=7"])
    with open(pasta / "mutopia-piano.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["hash", "dedup"])
        w.writerow(["mutopia-7", "0"])
    arquivos = {"mutopia-7": {"mxl": bi.Fatia(0, 10, 20, 30), "mid": bi.Fatia(1, 11, 21, 31)}}
    [o] = bi.ler_obras_mutopia(pasta, arquivos, {"mutopia-7": bi.Nivel(42, "key:1")})
    assert (o["composer"], o["source"], o["license"], o["is_dedup"]) == (
        "Frédéric Chopin", "Mutopia Project", "publicdomain", 0)
    assert (o["level"], o["level_why"], o["mid_shard"], o["mxl_crc"]) == (42, "key:1", 1, 30)
    assert o["attribution"] == "Typeset by Fulano."
    with pytest.raises(ValueError, match="sem MXL e MIDI"):
        bi.ler_obras_mutopia(pasta, {}, None)
