#!/usr/bin/env python3
"""Passo 13: gera o índice de teste do app (app/test/fixtures/indice_teste.sqlite).

Usa as mesmas funções do passo 04 (`build_index.gravar_banco`), então o esquema
é idêntico ao do índice de verdade. As obras são inventadas (só para teste),
com títulos de domínio público e casos de borda: acento, cirílico, sem nível,
sem MXL, sem compositor e sem duplicata.

Uso:
    python3 tool/gerar_indice_teste.py
"""

from __future__ import annotations

import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_index as bi  # noqa: E402

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = RAIZ / "app" / "test" / "fixtures" / "indice_teste.sqlite"

# (título, compositor, nível ou None, n_views, nota ou None, n_ratings, dedup, tem MXL, tem MIDI)
OBRAS = [
    ("Humoresque Op. 101 No. 7", "Antonín Dvořák", 35, 500, 4.5, 10, True, True, True),
    ("Poetic Tone Pictures Op. 85", "Antonín Dvořák", 60, 200, 4.0, 3, True, True, True),
    ("Slavonic Dance Op. 46 No. 8", "Antonín Dvořák", None, 50, None, None, False, True, True),
    ("Air on the G String", "Johann Sebastian Bach", 20, 1000, 4.9, 80, True, True, True),
    ("Prelude in C BWV 846", "Johann Sebastian Bach", 30, 900, 4.8, 60, True, True, True),
    ("Вальс", "Пётр Ильич Чайковский", 45, 120, 4.2, 5, True, True, True),
    ("Sonata Pathétique", "Ludwig van Beethoven", 75, 700, 4.7, 40, True, False, True),
    ("Happy Birthday to You", "", 5, 90, 3.5, 2, True, True, True),
    ("Piano Sonata No. 1 (cópia)", "", None, 4, None, None, False, True, True),
    ("Sonata in C Hob XVI:35", "Joseph Haydn", 55, 150, 4.1, 7, True, True, True),
    ("Grand Étude de Concert", "Franz Liszt", 100, 300, None, None, True, True, True),
    ("Sem arquivo de MXL", "Franz Liszt", 88, 10, 3.0, 1, True, False, True),
]


# Origem e licença (passo 19) das obras que não são do PDMX ou não são
# domínio público: título -> (license, source, source_url, attribution).
ORIGEM = {
    "Prelude in C BWV 846": (
        "cc-by-sa-4.0",
        "Mutopia Project",
        "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=5",
        "Typeset in LilyPond by Digitação de teste, published in the Mutopia Project "
        "(piece 5): https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=5.",
    ),
    "Air on the G String": ("cc-zero", "PDMX", None, None),
}


# Um método (passo 23): título -> (lição, posição). A ordem do livro não é a alfabética.
METODO = "Método de Teste"
LICOES = {"Prelude in C BWV 846": (1, 1), "Happy Birthday to You": (2, 2)}


# Semelhantes (D29): (título, título, score).
SEMELHANTES = [
    ("Prelude in C BWV 846", "Air on the G String", 0.62),
    ("Prelude in C BWV 846", "Piano Sonata No. 1 (cópia)", 0.97),
]


def _arquivo(i: int, kind: str) -> dict:
    return {
        f"{kind}_shard": 0,
        f"{kind}_off": 1000 * (i + 1),
        f"{kind}_len": 100 + i,
        f"{kind}_crc": 0x1000 + i,
    }


def montar() -> tuple[list[dict], dict[str, int]]:
    obras: list[dict] = []
    for i, (titulo, compositor, nivel, views, nota, n_nota, dedup, mxl, mid) in enumerate(OBRAS):
        obra = {
            "hash": f"Qm{i:02d}" + "a" * 40,
            "song": titulo,
            "title": titulo,
            "composer": compositor,
            "artist": None,
            "genres": "Classical",
            "rating": nota,
            "n_ratings": n_nota,
            "n_views": views,
            "is_dedup": 1 if dedup else 0,
            "license": "publicdomain",
            "source": "PDMX",
            "source_url": None,
            "attribution": None,
            "level": nivel,
            "level_why": "triplet,load:leaps" if nivel else None,
            **bi.SEM_METODO,
        }
        if titulo in LICOES:
            licao, posicao = LICOES[titulo]
            obra |= {"method": METODO, "lesson": licao, "method_pos": posicao}
        if titulo in ORIGEM:
            obra["license"], obra["source"], obra["source_url"], obra["attribution"] = ORIGEM[titulo]
        obra.update(_arquivo(i, "mxl") if mxl else {"mxl_shard": None, "mxl_off": None, "mxl_len": None, "mxl_crc": None})
        obra.update(_arquivo(i, "mid") if mid else {"mid_shard": None, "mid_off": None, "mid_len": None, "mid_crc": None})
        obras.append(obra)
    compositores = Counter(o["composer"] for o in obras if o["composer"])
    return obras, dict(compositores)


def main() -> int:
    obras, compositores = montar()
    meta = {
        "schema_version": bi.SCHEMA_VERSION,
        "dataset_version": "teste-1",
        "pdmx_version": "teste",
        "built_at": "2026-12-18",
        "works": str(len(obras)),
        "works_mxl": str(sum(1 for o in obras if o["mxl_shard"] is not None)),
        "works_mid": str(sum(1 for o in obras if o["mid_shard"] is not None)),
        "works_level": str(sum(1 for o in obras if o["level"] is not None)),
        "composers": str(len(compositores)),
        "credit": "Obras inventadas para teste do app",
    }
    DESTINO.parent.mkdir(parents=True, exist_ok=True)
    if DESTINO.exists():
        DESTINO.unlink()
    bi.numerar(obras, {})
    ids = {o["song"]: o["id"] for o in obras}
    semelhantes = [
        par
        for a, b, score in SEMELHANTES
        for par in ((ids[a], ids[b], score), (ids[b], ids[a], score))
    ]
    bi.gravar_banco(DESTINO, obras, compositores, meta, semelhantes)
    print(f"{DESTINO}: {len(obras)} obras, {len(compositores)} compositores")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
