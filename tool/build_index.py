#!/usr/bin/env python3
"""Passos 04 e 10: gera o índice SQLite do catálogo (D5) e o manifest.json (D3, D4).

Uso (passo 10, só piano e com nível):
    python3 tool/build_index.py --src ~/dados/pdmx --out dist/ \
        --lista dist/piano.csv --niveis dist/niveis.jsonl \
        --escada dist/nivelar/escada.json

--src       pasta com PDMX.csv (passo 02)
--out       pasta com entries.csv e as fatias (passo 03). Recebe:
            index.sqlite, index.sqlite.gz e manifest.json
--base-url  URL base dos arquivos (pode repetir; padrão: release dados-v3)
--lista     CSV com a coluna hash: só essas obras (as de piano do passo 06)
--niveis    JSONL do passo 08 (`nivelar`): level e level_why de cada obra.
            Obra sem nível (não medida) fica com level NULL.
--escada    escada.json do passo 08: as versões da regra vão para `meta`
--pianomidi pasta dist/ com pianomidi.csv e pianomidi-niveis.jsonl (passo 09):
            as peças do piano-midi.de entram no índice, com licença e crédito
            por obra; use o mesmo --pianomidi do build_shards
--semelhantes  semelhantes.csv do tool/semelhantes.py (D29): vai para a tabela
            `similar`; sem ele, a tabela fica vazia

Regras:
- Só obras com subset:no_license_conflict == True (D1).
- Com --lista, só as obras dela (as outras não contam em nada).
- Obra sem MXL nem MIDI (36 no filtro) fica de fora e é contada à parte.
  Obra com só um dos tipos entra, com os campos do outro tipo em NULL.
- "NA" vira NULL, exceto composer, que vira '' (desconhecido, ver o esquema).
- song: song_name; se faltar, title; se faltar, os 12 primeiros caracteres
  do hash.
- Os nomes de tool/correcoes.csv (D28) são trocados depois da limpeza.
- composers: um nome por linha (sem ''), com o número de obras.
- works_fts é reconstruída a partir de works (unicode61 remove_diacritics 2).
  O FTS5 confere o próprio conteúdo ('integrity-check') antes de gravar.
- index.sqlite.gz é gzip -9, sem nome e com data 0. built_at é a data da
  execução: no mesmo dia, reexecutar gera os mesmos bytes.
"""

from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
import re
import shutil
import sqlite3
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from contextlib import closing
from dataclasses import dataclass
from datetime import date
from pathlib import Path

import correcoes
from nomes_catalogo import limpar_obras

KINDS = ("mxl", "mid")
NA = "NA"
DATASET_VERSION = "pdmx-v9-piano-10"  # o número da release dados-vN
PDMX_VERSION = "v9"
SCHEMA_VERSION = "5"
PDMX = "PDMX"
MUTOPIA = "Mutopia Project"
PIANOMIDI = "piano-midi.de"
LICENCA_PIANOMIDI = "cc-by-sa-3.0-de"  # vem do pianomidi.csv; aqui só se confere
CREDITO_PIANOMIDI = "piano-midi.de (Bernd Krueger), CC BY-SA 3.0 DE"
NIFC = "Chopin Institute"
LICENCA_NIFC = "cc-by-4.0"
CREDITO_NIFC = "The Fryderyk Chopin Institute (chopinscores.org, polishscores.org), CC BY 4.0"
# O critério com que o nível foi aceito (D16), gravado em `meta`.
CRITERIO_NIVEL = (
    "D16: na referência separada, >= 2/3 a até 20 níveis do alvo e <= 5% "
    "rotuladas mais fáceis por mais de 20 níveis"
)
MIN_APP_VERSION = 1
BASE_URL_PADRAO = (
    "https://github.com/mkanada/partituras-livres/releases/download/dados-v3/"
)
CREDITO = (
    "PDMX v9 (Long et al., arXiv:2409.10831; Zenodo, DOI 10.5281/zenodo.15571083), "
    "CC-BY 4.0"
)
_CC_MUTOPIA = re.compile(r"Creative Commons Attribution(-ShareAlike)? (\d\.\d)")
PREFIXO_HASH = 12  # quantos caracteres do hash viram nome, sem song_name nem title
COPY_BUF = 1 << 20
FATIA_RE = re.compile(r"(mxl|mid)-(\d{3})\.zip")

SCHEMA = """
CREATE TABLE works (
  id          INTEGER PRIMARY KEY,
  hash        TEXT NOT NULL UNIQUE,
  song        TEXT NOT NULL,
  title       TEXT,
  composer    TEXT,
  artist      TEXT,
  genres      TEXT,
  rating      REAL,
  n_ratings   INTEGER,
  n_views     INTEGER,
  is_dedup    INTEGER,
  license     TEXT,
  source      TEXT,  -- 'PDMX' ou 'Mutopia Project' (passo 19)
  source_url  TEXT,  -- página da peça na origem (só Mutopia)
  attribution TEXT,  -- crédito do MusicXML: quem digitou e a página (só Mutopia)
  level       INTEGER,  -- 1 a 100 (D12, D16); NULL = não avaliada
  level_why   TEXT,     -- códigos do motivo, separados por vírgula ('triplet,load:leaps')
  method      TEXT,     -- nome do método a que a peça pertence (passo 23); NULL = nenhum
  lesson      INTEGER,  -- lição do método
  method_pos  INTEGER,  -- posição no método, a partir de 1: a ordem do livro
  mxl_shard   INTEGER, mxl_off INTEGER, mxl_len INTEGER, mxl_crc INTEGER,
  mid_shard   INTEGER, mid_off INTEGER, mid_len INTEGER, mid_crc INTEGER
);
CREATE INDEX idx_works_composer ON works(composer, song);
CREATE INDEX idx_works_level ON works(level, song);

CREATE TABLE composers (name TEXT PRIMARY KEY, n INTEGER) WITHOUT ROWID;

CREATE VIRTUAL TABLE works_fts USING fts5(
  song, title, composer, artist,
  content='works', content_rowid='id',
  tokenize = 'unicode61 remove_diacritics 2'
);

-- Partituras semelhantes pelas notas (D29); cada par aparece nos dois sentidos.
CREATE TABLE similar (
  work_id  INTEGER NOT NULL,
  other_id INTEGER NOT NULL,
  score    REAL NOT NULL,  -- 0 a 1: trechos em comum / trechos da obra menor
  PRIMARY KEY (work_id, other_id)
) WITHOUT ROWID;

CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
"""

INSERIR_OBRA = """
INSERT INTO works (
  id, hash, song, title, composer, artist, genres, rating, n_ratings,
  n_views, is_dedup, license, source, source_url, attribution,
  level, level_why, method, lesson, method_pos,
  mxl_shard, mxl_off, mxl_len, mxl_crc,
  mid_shard, mid_off, mid_len, mid_crc
) VALUES (
  :id, :hash, :song, :title, :composer, :artist, :genres, :rating,
  :n_ratings, :n_views, :is_dedup, :license, :source, :source_url,
  :attribution, :level, :level_why, :method, :lesson, :method_pos,
  :mxl_shard, :mxl_off, :mxl_len, :mxl_crc,
  :mid_shard, :mid_off, :mid_len, :mid_crc
)
"""


@dataclass(frozen=True)
class Fatia:
    """Onde está um arquivo: número da fatia, posição do dado, tamanho, CRC-32."""

    shard: int
    off: int
    len: int
    crc: int


def _texto(valor: str) -> str | None:
    """Valor do CSV como texto; "NA" e vazio viram None."""
    t = valor.strip()
    return None if t in ("", NA) else t


def _inteiro(valor: str) -> int | None:
    t = _texto(valor)
    return None if t is None else int(t)


def _real(valor: str) -> float | None:
    t = _texto(valor)
    return None if t is None else float(t)


def listar_fatias(out_dir: Path, kind: str) -> list[str]:
    """Nomes das fatias de um tipo, em ordem. Devem ser 000, 001, ... sem buracos."""
    nomes = sorted(p.name for p in out_dir.glob(f"{kind}-*.zip"))
    esperados = [f"{kind}-{i:03d}.zip" for i in range(len(nomes))]
    if nomes != esperados:
        raise ValueError(f"fatias de {kind} fora de sequência: {nomes}")
    return nomes


def ler_entries(caminho: Path, n_fatias: dict[str, int]) -> dict[str, dict[str, Fatia]]:
    """Lê entries.csv (passo 03): {hash: {kind: Fatia}}."""
    arquivos: dict[str, dict[str, Fatia]] = {}
    with open(caminho, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            kind = linha["kind"]
            if kind not in KINDS:
                raise ValueError(f"tipo desconhecido em entries.csv: {kind!r}")
            m = FATIA_RE.fullmatch(linha["shard"])
            if m is None or m.group(1) != kind:
                raise ValueError(f"fatia inesperada para {kind}: {linha['shard']!r}")
            numero = int(m.group(2))
            if numero >= n_fatias[kind]:
                raise ValueError(f"entries.csv cita fatia inexistente: {linha['shard']}")
            h = linha["hash"]
            por_tipo = arquivos.setdefault(h, {})
            if kind in por_tipo:
                raise ValueError(f"{kind} repetido para o hash {h}")
            por_tipo[kind] = Fatia(
                shard=numero,
                off=int(linha["data_offset"]),
                len=int(linha["size"]),
                crc=int(linha["crc32"]),
            )
    return arquivos


@dataclass(frozen=True)
class Nivel:
    """O nível de uma obra (passo 08): 1 a 100 e os códigos do motivo."""

    level: int
    why: str


def ler_lista(caminho: Path) -> set[str]:
    """Os hashes da coluna `hash` de um CSV (ex.: dist/piano.csv)."""
    with open(caminho, newline="", encoding="utf-8") as f:
        leitor = csv.DictReader(f)
        if "hash" not in (leitor.fieldnames or []):
            raise ValueError(f"{caminho} não tem a coluna hash")
        return {linha["hash"] for linha in leitor if linha["hash"]}


def ler_niveis(caminho: Path) -> tuple[dict[str, Nivel], set[str]]:
    """Lê o JSONL do `nivelar`: {hash: Nivel} das obras com nível, e as versões
    da regra que aparecem (deve ser uma só)."""
    niveis: dict[str, Nivel] = {}
    versoes: set[str] = set()
    with open(caminho, encoding="utf-8") as f:
        for n, texto in enumerate(f, 1):
            if not texto.strip():
                continue
            r = json.loads(texto)
            if not r.get("ok"):
                continue
            nivel = r["nivel"]
            if not isinstance(nivel, int) or not 1 <= nivel <= 100:
                raise ValueError(f"{caminho}:{n}: nível fora de 1 a 100: {nivel!r}")
            if r["hash"] in niveis:
                raise ValueError(f"{caminho}:{n}: hash repetido: {r['hash']}")
            niveis[r["hash"]] = Nivel(nivel, ",".join(r.get("codigos", [])))
            if "versao" in r:
                versoes.add(r["versao"])
    if len(versoes) > 1:
        raise ValueError(f"{caminho}: níveis de regras diferentes: {sorted(versoes)}")
    return niveis, versoes


def codigo_licenca_mutopia(nome: str) -> str:
    """Licença do mutopia.csv no código do índice (o mesmo estilo do PDMX):
    'publicdomain' ou 'cc-by-<versão>' / 'cc-by-sa-<versão>'. Nome desconhecido falha."""
    nome = nome.strip()
    if nome == "Public Domain":
        return "publicdomain"
    m = _CC_MUTOPIA.fullmatch(nome)
    if m is None:
        raise ValueError(f"licença do Mutopia fora do previsto: {nome!r}")
    sa = "-sa" if m.group(1) else ""
    return f"cc-by{sa}-{m.group(2)}"


def credito_do_mxl(caminho: Path) -> str:
    """O <rights type="attribution"> do MusicXML do Mutopia: quem digitou e a página.
    Sem crédito falha, porque as licenças CC BY e BY-SA exigem atribuição."""
    with zipfile.ZipFile(caminho) as z:
        nomes = [n for n in z.namelist() if n.endswith(".musicxml")]
        if len(nomes) != 1:
            raise ValueError(f"{caminho}: esperado um .musicxml, achei {nomes}")
        raiz = ET.fromstring(z.read(nomes[0]))
    texto = raiz.findtext("./identification/rights[@type='attribution']")
    if not texto or not texto.strip():
        raise ValueError(f"{caminho}: MusicXML sem crédito (rights attribution)")
    return texto.strip()


def origem_mutopia(linha: dict, caminho_mxl: Path) -> dict:
    """Campos de origem de uma peça do Mutopia (passo 19): a linha de dist/mutopia.csv
    e o MXL dela. Saem com os mesmos nomes das colunas de `works`."""
    return {
        "license": codigo_licenca_mutopia(linha["licenca"]),
        "source": MUTOPIA,
        "source_url": _texto(linha["url"]),
        "attribution": credito_do_mxl(caminho_mxl),
    }


SEM_METODO = {"method": None, "lesson": None, "method_pos": None}


def metodo_de(linha: dict) -> dict:
    """Os campos de método (passo 23) de uma linha do mutopia.csv; sem eles, NULL."""
    nome = _texto(linha.get("metodo") or "")
    if nome is None:
        return dict(SEM_METODO)
    return {"method": nome, "lesson": int(linha["licao"]), "method_pos": int(linha["posicao"])}


def _obra(
    h: str, linha: dict, arquivos: dict[str, Fatia], nivel: Nivel | None = None
) -> dict:
    obra = {
        "hash": h,
        "song": _texto(linha["song_name"]) or _texto(linha["title"]) or h[:PREFIXO_HASH],
        "title": _texto(linha["title"]),
        "composer": _texto(linha["composer_name"]) or "",
        "artist": _texto(linha["artist_name"]),
        "genres": _texto(linha["genres"]),
        "rating": _real(linha["rating"]),
        "n_ratings": _inteiro(linha["n_ratings"]),
        "n_views": _inteiro(linha["n_views"]),
        "is_dedup": 1 if linha["subset:deduplicated"] == "True" else 0,
        "license": _texto(linha["license"]),
        "source": PDMX,
        "source_url": None,
        "attribution": None,
        "level": None if nivel is None else nivel.level,
        "level_why": None if nivel is None else (nivel.why or None),
        **SEM_METODO,
    }
    for kind in KINDS:
        f = arquivos.get(kind)
        obra[f"{kind}_shard"] = None if f is None else f.shard
        obra[f"{kind}_off"] = None if f is None else f.off
        obra[f"{kind}_len"] = None if f is None else f.len
        obra[f"{kind}_crc"] = None if f is None else f.crc
    return obra


def ler_obras(
    csv_path: Path,
    arquivos: dict[str, dict[str, Fatia]],
    lista: set[str] | None = None,
    niveis: dict[str, Nivel] | None = None,
    ignorar: set[str] | None = None,
) -> tuple[list[dict], dict[str, int]]:
    """Lê o PDMX.csv (filtro D1; com [lista], só as obras dela) e devolve as obras
    que têm arquivo, com o nível de [niveis] quando houver."""
    obras: list[dict] = []
    vistos: set[str] = set()
    contagem = {"filtro": 0, "sem_arquivo": 0}
    csv.field_size_limit(2**31 - 1)
    with open(csv_path, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha["subset:no_license_conflict"] != "True":
                continue
            h = Path(linha["path"]).stem
            if lista is not None and h not in lista:
                continue
            contagem["filtro"] += 1
            if h in vistos:
                raise ValueError(f"hash repetido no CSV: {h}")
            vistos.add(h)
            por_tipo = arquivos.get(h)
            if not por_tipo:
                contagem["sem_arquivo"] += 1
                continue
            obras.append(_obra(h, linha, por_tipo, (niveis or {}).get(h)))
    if lista is not None and lista - vistos:
        faltam = sorted(lista - vistos)
        raise ValueError(
            f"{len(faltam)} obras da lista fora do filtro D1, ex.: {faltam[0]}"
        )
    fora = set(arquivos) - vistos - (ignorar or set())
    if fora:
        raise ValueError(
            f"{len(fora)} hashes de entries.csv fora do filtro D1"
            f"{' e da lista' if lista is not None else ''}, "
            f"ex.: {sorted(fora)[0]}. Rode o passo 03 de novo com o mesmo "
            "PDMX.csv (e a mesma --lista)."
        )
    return obras, contagem


def nome_do_compositor_mutopia(texto: str) -> str:
    """'by J. S. Bach (1685–1750)' -> 'J. S. Bach' (o PDMX também não traz datas)."""
    nome = re.sub(r"\(.*", "", texto).strip()
    return re.sub(r"^by\s+", "", nome, flags=re.I).strip()


def ler_obras_mutopia(
    pasta: Path, arquivos: dict[str, dict[str, Fatia]], niveis: dict[str, Nivel] | None = None
) -> list[dict]:
    """As peças do Mutopia (passo 19): `pasta` tem mutopia-piano.csv (as de piano, com
    `dedup`), mutopia.csv (metadados e licença) e mutopia/<id>.mxl (para o crédito).
    Peça sem MXL ou MIDI nas fatias é erro: o entries.csv tem de vir do mesmo --mutopia."""
    meta = {r["id"]: r for r in csv.DictReader(
        open(pasta / "mutopia.csv", newline="", encoding="utf-8"))}
    obras: list[dict] = []
    with open(pasta / "mutopia-piano.csv", newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            h = linha["hash"]
            por_tipo = arquivos.get(h)
            if not por_tipo or set(por_tipo) != set(KINDS):
                raise ValueError(f"{h}: sem MXL e MIDI nas fatias; rode build_shards --mutopia")
            m = meta[h]
            titulo = _texto(m["titulo"]) or h
            obra = {
                "hash": h,
                "song": titulo,
                "title": titulo,
                "composer": nome_do_compositor_mutopia(m["compositor"]),
                "artist": _texto(m["arranjador"]),
                "genres": None,
                "rating": None,
                "n_ratings": None,
                "n_views": None,
                "is_dedup": int(linha["dedup"]),
                "level": None if niveis is None or h not in niveis else niveis[h].level,
                "level_why": None if niveis is None or h not in niveis else (niveis[h].why or None),
                **origem_mutopia(m, pasta / "mutopia" / f"{h}.mxl"),
                **metodo_de(m),
            }
            for kind in KINDS:
                f_ = por_tipo[kind]
                obra |= {f"{kind}_shard": f_.shard, f"{kind}_off": f_.off,
                         f"{kind}_len": f_.len, f"{kind}_crc": f_.crc}
            obras.append(obra)
    return obras


def _ler_obras_csv(
    csv_: Path, arquivos: dict[str, dict[str, Fatia]], niveis: dict[str, Nivel],
    fonte: str, licenca_esperada: str, opcao: str,
) -> list[dict]:
    """As peças de uma fonte com CSV próprio (id, titulo, compositor, licenca, url,
    atribuicao e, se houver, dedup), com o nível de [niveis]. Peça sem MXL e MIDI nas
    fatias, licença fora do previsto ou sem atribuição é erro."""
    obras: list[dict] = []
    with open(csv_, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            h = linha["id"]
            por_tipo = arquivos.get(h)
            if not por_tipo or set(por_tipo) != set(KINDS):
                raise ValueError(f"{h}: sem MXL e MIDI nas fatias; rode build_shards {opcao}")
            licenca = _texto(linha["licenca"])
            if licenca != licenca_esperada:
                raise ValueError(f"{h}: licença do {fonte} fora do previsto: {licenca!r}")
            atribuicao = _texto(linha["atribuicao"])
            if atribuicao is None:
                raise ValueError(f"{h}: sem atribuição (a licença exige)")
            titulo = _texto(linha["titulo"]) or h
            nivel = niveis.get(h)
            obra = {
                "hash": h,
                "song": titulo,
                "title": titulo,
                "composer": _texto(linha["compositor"]) or "",
                "artist": None,
                "genres": None,
                "rating": None,
                "n_ratings": None,
                "n_views": None,
                "is_dedup": int(linha.get("dedup") or 1),
                "license": licenca,
                "source": fonte,
                "source_url": _texto(linha["url"]),
                "attribution": atribuicao,
                "level": None if nivel is None else nivel.level,
                "level_why": None if nivel is None else (nivel.why or None),
                **SEM_METODO,
            }
            for kind in KINDS:
                f_ = por_tipo[kind]
                obra |= {f"{kind}_shard": f_.shard, f"{kind}_off": f_.off,
                         f"{kind}_len": f_.len, f"{kind}_crc": f_.crc}
            obras.append(obra)
    return obras


def ler_obras_pianomidi(
    pasta: Path, arquivos: dict[str, dict[str, Fatia]], niveis: dict[str, Nivel]
) -> list[dict]:
    """As peças do piano-midi.de (passo 09). Não se deduplica por título: `is_dedup` é 1."""
    return _ler_obras_csv(pasta / "pianomidi.csv", arquivos, niveis, PIANOMIDI,
                          LICENCA_PIANOMIDI, "--pianomidi")


def ler_obras_nifc(
    pasta: Path, arquivos: dict[str, dict[str, Fatia]], niveis: dict[str, Nivel]
) -> list[dict]:
    """As peças do Instituto Chopin (D21). `dedup` vem do nifc.csv: 0 = outra fonte do
    catálogo já tem a obra."""
    return _ler_obras_csv(pasta / "nifc.csv", arquivos, niveis, NIFC, LICENCA_NIFC, "--nifc")


def ler_mxl(
    out: Path, fatias: dict[str, list[str]], arquivos: dict[str, dict[str, Fatia]], h: str
) -> bytes | None:
    """Os bytes do MXL de [h], lidos da fatia (ZIP "store": o arquivo está
    inteiro a partir de data_offset). Sem MXL, None."""
    f = arquivos.get(h, {}).get("mxl")
    if f is None:
        return None
    with open(out / fatias["mxl"][f.shard], "rb") as arq:
        arq.seek(f.off)
        return arq.read(f.len)


def contar_compositores(obras: list[dict]) -> dict[str, int]:
    return dict(Counter(o["composer"] for o in obras if o["composer"]))


def meta_do_nivel(escada: dict | None, versoes: set[str]) -> dict[str, str]:
    """As versões do nível (regra, escada do zywny, pesos) e o critério (D16)."""
    meta = {"level_criterion": CRITERIO_NIVEL}
    if versoes:
        meta["level_version"] = next(iter(versoes))
    if escada is not None:
        v = escada["versao"]
        meta["level_rule"] = str(v["regra"])
        meta["level_ladder"] = str(v["escada"])
        meta["level_params"] = json.dumps(
            {
                "pesos": escada["pesos"],
                "salto": escada.get("salto", "salto"),
                "percentil_carga": v.get("percentil_carga"),
                "limites": escada.get("limites"),
            },
            ensure_ascii=False,
            sort_keys=True,
            separators=(",", ":"),
        )
    return meta


def meta_do_indice(obras: list[dict], composers: dict[str, int], hoje: str) -> dict[str, str]:
    return {
        "schema_version": SCHEMA_VERSION,
        "dataset_version": DATASET_VERSION,
        "pdmx_version": PDMX_VERSION,
        "built_at": hoje,
        "works": str(len(obras)),
        "works_mxl": str(sum(1 for o in obras if o["mxl_shard"] is not None)),
        "works_mid": str(sum(1 for o in obras if o["mid_shard"] is not None)),
        "works_level": str(sum(1 for o in obras if o["level"] is not None)),
        "composers": str(len(composers)),
        "credit": CREDITO,
    }


def ler_ids(indice: Path) -> dict[str, int]:
    """hash -> id de um índice já publicado."""
    with closing(sqlite3.connect(f"{indice.resolve().as_uri()}?mode=ro", uri=True)) as con:
        return dict(con.execute("SELECT hash, id FROM works"))


def numerar(obras: list[dict], ids: dict[str, int]) -> None:
    """Dá o id de cada obra. O app liga o arquivo baixado à obra pelo id, então a obra já
    publicada (`ids`) mantém o dela, e a nova recebe um número que nunca foi usado."""
    proximo = max(ids.values(), default=0) + 1
    for o in obras:
        o["id"] = ids.get(o["hash"])
        if o["id"] is None:
            o["id"], proximo = proximo, proximo + 1


def ler_semelhantes(caminho: Path, obras: list[dict]) -> list[tuple[int, int, float]]:
    """O semelhantes.csv (a, b, score) com os ids do índice, cada par nos dois sentidos."""
    ids = {o["hash"]: o["id"] for o in obras}
    linhas: list[tuple[int, int, float]] = []
    with open(caminho, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["a"] not in ids or r["b"] not in ids:
                raise ValueError(f"{caminho}: par fora do índice: {r['a']}, {r['b']}")
            a, b, score = ids[r["a"]], ids[r["b"]], float(r["score"])
            linhas += [(a, b, score), (b, a, score)]
    return sorted(linhas)


def gravar_banco(
    caminho: Path, obras: list[dict], composers: dict[str, int], meta: dict[str, str],
    semelhantes: list[tuple[int, int, float]] | None = None,
) -> None:
    con = sqlite3.connect(caminho)
    try:
        con.executescript(SCHEMA)
        with con:
            con.executemany(INSERIR_OBRA, obras)
            con.executemany(
                "INSERT INTO composers (name, n) VALUES (?, ?)", sorted(composers.items())
            )
            con.executemany(
                "INSERT INTO similar (work_id, other_id, score) VALUES (?, ?, ?)",
                semelhantes or [],
            )
            con.executemany("INSERT INTO meta (key, value) VALUES (?, ?)", sorted(meta.items()))
            con.execute("INSERT INTO works_fts(works_fts) VALUES ('rebuild')")
            # rank=1: confere o FTS contra a tabela works (conteúdo externo)
            con.execute("INSERT INTO works_fts(works_fts, rank) VALUES ('integrity-check', 1)")
        resultado = con.execute("PRAGMA integrity_check").fetchone()[0]
        if resultado != "ok":
            raise RuntimeError(f"integrity_check do índice: {resultado}")
        con.execute("VACUUM")
    finally:
        con.close()


def comprimir(origem: Path, destino: Path) -> None:
    """gzip -9 sem nome original e com data 0, para o mesmo banco gerar os mesmos bytes."""
    with open(origem, "rb") as entrada, open(destino, "wb") as saida:
        with gzip.GzipFile(
            filename="", mode="wb", fileobj=saida, mtime=0, compresslevel=9
        ) as gz:
            shutil.copyfileobj(entrada, gz, COPY_BUF)


def sha256_de(caminho: Path) -> str:
    h = hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(COPY_BUF), b""):
            h.update(bloco)
    return h.hexdigest()


def gravar_manifesto(
    caminho: Path,
    sha256: str,
    tamanho: int,
    base_urls: list[str],
    fatias: dict[str, list[str]],
) -> None:
    manifesto = {
        "dataset_version": DATASET_VERSION,
        "index": {"url": "index.sqlite.gz", "sha256": sha256, "size": tamanho},
        "base_urls": base_urls,
        "shards": {kind: fatias[kind] for kind in KINDS},
        "min_app_version": MIN_APP_VERSION,
    }
    caminho.write_text(
        json.dumps(manifesto, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )


def _mb(bytes_: int) -> str:
    return f"{bytes_ / (1024 * 1024):,.1f} MiB".replace(",", ".")


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Gera o índice SQLite e o manifest (passo 04).")
    ap.add_argument(
        "--src", required=True, type=Path, help="pasta com PDMX.csv (passo 02)"
    )
    ap.add_argument(
        "--out",
        type=Path,
        default=Path("dist"),
        help="pasta com entries.csv e as fatias; recebe o índice (padrão: dist/)",
    )
    ap.add_argument(
        "--base-url",
        action="append",
        dest="base_urls",
        help="URL base dos arquivos, terminada em /; pode repetir (espelhos). "
        "Padrão: a release dados-v3 do GitHub.",
    )
    ap.add_argument(
        "--lista", type=Path, help="CSV com a coluna hash: só essas obras (passo 10)"
    )
    ap.add_argument(
        "--niveis", type=Path, help="JSONL do nivelar (passo 08): o nível de cada obra"
    )
    ap.add_argument(
        "--mutopia",
        type=Path,
        help="pasta com mutopia.csv, mutopia-piano.csv e mutopia/ (passo 19): "
        "as peças entram no índice; use o mesmo --mutopia do build_shards",
    )
    ap.add_argument(
        "--escada", type=Path, help="escada.json do passo 08: versões em meta"
    )
    ap.add_argument(
        "--pianomidi",
        type=Path,
        help="pasta dist/ com as peças do piano-midi.de e os níveis (passo 09); "
        "o mesmo valor do build_shards",
    )
    ap.add_argument(
        "--nifc",
        type=Path,
        help="pasta dist/ com nifc.csv e nifc-niveis.jsonl (Instituto Chopin, D21)",
    )
    ap.add_argument(
        "--ids",
        type=Path,
        help="index.sqlite da última release: as obras dela mantêm o id. Obrigatório para "
        "publicar: sem ele, os arquivos baixados no app podem apontar para outra obra",
    )
    ap.add_argument(
        "--semelhantes", type=Path, help="semelhantes.csv do tool/semelhantes.py (D29)"
    )
    args = ap.parse_args(argv)

    base_urls = args.base_urls or [BASE_URL_PADRAO]
    for url in base_urls:
        if not url.startswith(("https://", "http://")) or not url.endswith("/"):
            ap.error(f"URL base inválida (precisa de http(s) e terminar em /): {url}")

    csv_path = args.src.expanduser() / "PDMX.csv"
    out = args.out.expanduser()
    entries = out / "entries.csv"
    for caminho in (csv_path, entries, args.lista, args.niveis, args.escada, args.ids,
                    args.semelhantes):
        if caminho is not None and not caminho.is_file():
            ap.error(f"arquivo não encontrado: {caminho}")
    if args.escada is not None and args.niveis is None:
        ap.error("--escada só vale com --niveis")

    # Lido antes de apagar os arquivos antigos: --ids pode ser o índice da própria --out.
    ids = {} if args.ids is None else ler_ids(args.ids)
    banco = out / "index.sqlite"
    gz = out / "index.sqlite.gz"
    manifesto = out / "manifest.json"
    for antigo in (banco, gz, manifesto):
        antigo.unlink(missing_ok=True)

    fatias = {kind: listar_fatias(out, kind) for kind in KINDS}
    arquivos = ler_entries(entries, {kind: len(fatias[kind]) for kind in KINDS})
    lista = None if args.lista is None else ler_lista(args.lista)
    niveis, versoes = (None, set()) if args.niveis is None else ler_niveis(args.niveis)
    escada = (
        None
        if args.escada is None
        else json.loads(args.escada.read_text(encoding="utf-8"))
    )
    pianomidi = []
    if args.pianomidi is not None:
        pasta_pm = args.pianomidi.expanduser()
        niveis_pm, versoes_pm = ler_niveis(pasta_pm / "pianomidi-niveis.jsonl")
        niveis = {**(niveis or {}), **niveis_pm}  # ids pm-* não colidem com os do PDMX
        versoes |= versoes_pm
        if len(versoes) > 1:
            raise ValueError(f"níveis de regras diferentes: {sorted(versoes)}")
        pianomidi = ler_obras_pianomidi(pasta_pm, arquivos, niveis)
    nifc = []
    if args.nifc is not None:
        pasta_nifc = args.nifc.expanduser()
        niveis_nifc, versoes_nifc = ler_niveis(pasta_nifc / "nifc-niveis.jsonl")
        versoes |= versoes_nifc
        if len(versoes) > 1:
            raise ValueError(f"níveis de regras diferentes: {sorted(versoes)}")
        niveis = {**(niveis or {}), **niveis_nifc}
        nifc = ler_obras_nifc(pasta_nifc, arquivos, niveis)
    mutopia = []
    if args.mutopia is not None:
        pasta_mutopia = args.mutopia.expanduser()
        mutopia = ler_obras_mutopia(pasta_mutopia, arquivos, niveis)
    obras, contagem = ler_obras(
        csv_path,
        arquivos,
        lista,
        niveis,
        ignorar={o["hash"] for o in mutopia + pianomidi + nifc},
    )
    obras += mutopia + pianomidi + nifc
    limpeza = limpar_obras(obras, lambda h: ler_mxl(out, fatias, arquivos, h))
    corrigidos = correcoes.corrigir_nomes(obras, correcoes.ler())
    numerar(obras, ids)
    semelhantes = (
        [] if args.semelhantes is None else ler_semelhantes(args.semelhantes, obras)
    )
    composers = contar_compositores(obras)
    print(
        f"Obras no filtro (no_license_conflict"
        f"{' e na lista' if lista is not None else ''}): {contagem['filtro']}"
    )
    print(f"  sem MXL nem MIDI, ficam de fora: {contagem['sem_arquivo']}")
    if mutopia:
        print(f"  do Mutopia: {len(mutopia)}")
    if pianomidi:
        print(f"  do piano-midi.de: {len(pianomidi)}")
    if nifc:
        print(f"  do Instituto Chopin: {len(nifc)}")
    print(f"  nomes arrumados (passo 20): {limpeza}")
    print(f"  nomes corrigidos (D28): {corrigidos}")
    print(f"  pares de semelhantes (D29): {len(semelhantes) // 2}")
    print(f"  no índice: {len(obras)} (compositores distintos: {len(composers)})")
    if niveis is not None:
        com = [o["level"] for o in obras if o["level"] is not None]
        print(f"  com nível: {len(com)}; sem nível (NULL): {len(obras) - len(com)}")
        for ini in range(1, 101, 10):
            n = sum(1 for x in com if ini <= x < ini + 10)
            print(f"    {ini:3d}-{ini + 9:3d}: {n:5d} {'#' * round(60 * n / max(1, len(com)))}")

    if ids:
        novas = sum(1 for o in obras if o["hash"] not in ids)
        print(f"  ids mantidos: {len(obras) - novas}; obras novas: {novas}")
    else:
        print("  AVISO: sem --ids; não publique este índice (os ids podem mudar)")

    print(f"Gravando {banco.name} ...")
    meta = meta_do_indice(obras, composers, date.today().isoformat())
    if pianomidi:
        meta["credit"] += f"; {CREDITO_PIANOMIDI}"
    if nifc:
        meta["credit"] += f"; {CREDITO_NIFC}"
    if niveis is not None:
        meta |= meta_do_nivel(escada, versoes)
    gravar_banco(banco, obras, composers, meta, semelhantes)
    print(f"  {banco.name}: {_mb(banco.stat().st_size)}")

    comprimir(banco, gz)
    print(f"  {gz.name}: {_mb(gz.stat().st_size)}")

    gravar_manifesto(
        manifesto, sha256_de(gz), gz.stat().st_size, base_urls, fatias
    )
    print(f"  {manifesto.name}: {len(fatias['mxl'])} fatias MXL, {len(fatias['mid'])} MIDI")
    return 0


if __name__ == "__main__":
    sys.exit(main())
