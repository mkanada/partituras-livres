#!/usr/bin/env python3
"""Passo 04: gera o índice SQLite do catálogo (D5) e o manifest.json (D3, D4).

Uso:
    python3 tool/build_index.py --src ~/dados/pdmx --out dist/

--src       pasta com PDMX.csv (passo 02)
--out       pasta com entries.csv e as fatias (passo 03). Recebe:
            index.sqlite, index.sqlite.gz e manifest.json
--base-url  URL base dos arquivos (pode repetir; padrão: release dados-v1)

Regras:
- Só obras com subset:no_license_conflict == True (D1).
- Obra sem MXL nem MIDI (36 no filtro) fica de fora e é contada à parte.
  Obra com só um dos tipos entra, com os campos do outro tipo em NULL.
- "NA" vira NULL, exceto composer, que vira '' (desconhecido, ver o esquema).
- song: song_name; se faltar, title; se faltar, os 12 primeiros caracteres
  do hash.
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
from collections import Counter
from dataclasses import dataclass
from datetime import date
from pathlib import Path

KINDS = ("mxl", "mid")
NA = "NA"
DATASET_VERSION = "pdmx-v9-nlc-1"
PDMX_VERSION = "v9"
SCHEMA_VERSION = "1"
MIN_APP_VERSION = 1
BASE_URL_PADRAO = (
    "https://github.com/mkanada/partituras-livres/releases/download/dados-v1/"
)
CREDITO = (
    "PDMX v9 (Long et al., arXiv:2409.10831; Zenodo, DOI 10.5281/zenodo.15571083), "
    "CC-BY 4.0"
)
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
  n_tracks    INTEGER,
  rating      REAL,
  n_ratings   INTEGER,
  n_views     INTEGER,
  is_dedup    INTEGER,
  license     TEXT,
  mxl_shard   INTEGER, mxl_off INTEGER, mxl_len INTEGER, mxl_crc INTEGER,
  mid_shard   INTEGER, mid_off INTEGER, mid_len INTEGER, mid_crc INTEGER
);
CREATE INDEX idx_works_composer ON works(composer, song);

CREATE TABLE composers (name TEXT PRIMARY KEY, n INTEGER) WITHOUT ROWID;

CREATE VIRTUAL TABLE works_fts USING fts5(
  song, title, composer, artist,
  content='works', content_rowid='id',
  tokenize = 'unicode61 remove_diacritics 2'
);

CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
"""

INSERIR_OBRA = """
INSERT INTO works (
  hash, song, title, composer, artist, genres, n_tracks, rating, n_ratings,
  n_views, is_dedup, license,
  mxl_shard, mxl_off, mxl_len, mxl_crc,
  mid_shard, mid_off, mid_len, mid_crc
) VALUES (
  :hash, :song, :title, :composer, :artist, :genres, :n_tracks, :rating,
  :n_ratings, :n_views, :is_dedup, :license,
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


def _obra(h: str, linha: dict, arquivos: dict[str, Fatia]) -> dict:
    obra = {
        "hash": h,
        "song": _texto(linha["song_name"]) or _texto(linha["title"]) or h[:PREFIXO_HASH],
        "title": _texto(linha["title"]),
        "composer": _texto(linha["composer_name"]) or "",
        "artist": _texto(linha["artist_name"]),
        "genres": _texto(linha["genres"]),
        "n_tracks": _inteiro(linha["n_tracks"]),
        "rating": _real(linha["rating"]),
        "n_ratings": _inteiro(linha["n_ratings"]),
        "n_views": _inteiro(linha["n_views"]),
        "is_dedup": 1 if linha["subset:deduplicated"] == "True" else 0,
        "license": _texto(linha["license"]),
    }
    for kind in KINDS:
        f = arquivos.get(kind)
        obra[f"{kind}_shard"] = None if f is None else f.shard
        obra[f"{kind}_off"] = None if f is None else f.off
        obra[f"{kind}_len"] = None if f is None else f.len
        obra[f"{kind}_crc"] = None if f is None else f.crc
    return obra


def ler_obras(
    csv_path: Path, arquivos: dict[str, dict[str, Fatia]]
) -> tuple[list[dict], dict[str, int]]:
    """Lê o PDMX.csv (filtro D1) e devolve as obras que têm arquivo."""
    obras: list[dict] = []
    vistos: set[str] = set()
    contagem = {"filtro": 0, "sem_arquivo": 0}
    csv.field_size_limit(2**31 - 1)
    with open(csv_path, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha["subset:no_license_conflict"] != "True":
                continue
            contagem["filtro"] += 1
            h = Path(linha["path"]).stem
            if h in vistos:
                raise ValueError(f"hash repetido no CSV: {h}")
            vistos.add(h)
            por_tipo = arquivos.get(h)
            if not por_tipo:
                contagem["sem_arquivo"] += 1
                continue
            obras.append(_obra(h, linha, por_tipo))
    fora = set(arquivos) - vistos
    if fora:
        raise ValueError(
            f"{len(fora)} hashes de entries.csv fora do filtro D1, "
            f"ex.: {sorted(fora)[0]}. Rode o passo 03 de novo com este PDMX.csv."
        )
    return obras, contagem


def contar_compositores(obras: list[dict]) -> dict[str, int]:
    return dict(Counter(o["composer"] for o in obras if o["composer"]))


def meta_do_indice(obras: list[dict], composers: dict[str, int], hoje: str) -> dict[str, str]:
    return {
        "schema_version": SCHEMA_VERSION,
        "dataset_version": DATASET_VERSION,
        "pdmx_version": PDMX_VERSION,
        "built_at": hoje,
        "works": str(len(obras)),
        "works_mxl": str(sum(1 for o in obras if o["mxl_shard"] is not None)),
        "works_mid": str(sum(1 for o in obras if o["mid_shard"] is not None)),
        "composers": str(len(composers)),
        "credit": CREDITO,
    }


def gravar_banco(
    caminho: Path, obras: list[dict], composers: dict[str, int], meta: dict[str, str]
) -> None:
    con = sqlite3.connect(caminho)
    try:
        con.executescript(SCHEMA)
        with con:
            con.executemany(INSERIR_OBRA, obras)
            con.executemany(
                "INSERT INTO composers (name, n) VALUES (?, ?)", sorted(composers.items())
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
        "Padrão: a release dados-v1 do GitHub.",
    )
    args = ap.parse_args(argv)

    base_urls = args.base_urls or [BASE_URL_PADRAO]
    for url in base_urls:
        if not url.startswith(("https://", "http://")) or not url.endswith("/"):
            ap.error(f"URL base inválida (precisa de http(s) e terminar em /): {url}")

    csv_path = args.src.expanduser() / "PDMX.csv"
    out = args.out.expanduser()
    entries = out / "entries.csv"
    for caminho in (csv_path, entries):
        if not caminho.is_file():
            ap.error(f"arquivo não encontrado: {caminho}")

    banco = out / "index.sqlite"
    gz = out / "index.sqlite.gz"
    manifesto = out / "manifest.json"
    for antigo in (banco, gz, manifesto):
        antigo.unlink(missing_ok=True)

    fatias = {kind: listar_fatias(out, kind) for kind in KINDS}
    arquivos = ler_entries(entries, {kind: len(fatias[kind]) for kind in KINDS})
    obras, contagem = ler_obras(csv_path, arquivos)
    composers = contar_compositores(obras)
    print(f"Obras no filtro (no_license_conflict): {contagem['filtro']}")
    print(f"  sem MXL nem MIDI, ficam de fora: {contagem['sem_arquivo']}")
    print(f"  no índice: {len(obras)} (compositores distintos: {len(composers)})")

    print(f"Gravando {banco.name} ...")
    gravar_banco(
        banco, obras, composers, meta_do_indice(obras, composers, date.today().isoformat())
    )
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
