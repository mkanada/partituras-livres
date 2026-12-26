#!/usr/bin/env python3
"""Acha partituras semelhantes pelas notas, sem olhar título nem compositor (D29).

Uso (depois do build_shards.py, antes do build_index.py):
    python3 tool/semelhantes.py --out dist/dados-vN

Lê os MXL das fatias de --out e grava ali `semelhantes.csv` (a, b, score), que o
`build_index.py --semelhantes` põe na tabela `similar`, lida pelo app.

Como: de cada obra, a nota mais aguda de cada ataque; desta linha, os intervalos entre
notas seguidas (assim, a mesma música noutro tom também casa); destes, os trechos de 8.
Score = trechos em comum / trechos da obra menor, de 0 a 1. Repetição escrita por extenso
não atrapalha, e um movimento casa com a sonata inteira.

- Trecho com menos de 4 intervalos diferentes (escala, trinado) não conta.
- Trecho presente em mais de 60 obras não conta: é fórmula comum.
- Obra com menos de 20 trechos não entra: pouco para comparar.
"""

from __future__ import annotations

import argparse
import csv
import io
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter, defaultdict
from collections.abc import Iterable
from fractions import Fraction
from itertools import combinations
from multiprocessing import Pool
from pathlib import Path

TRECHO = 8
VARIEDADE = 4
MAX_OBRAS = 60
MIN_TRECHOS = 20
MIN_SCORE = 0.5
_PASSOS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def linha_aguda(mxl: bytes) -> list[int]:
    """A altura MIDI mais aguda de cada ataque, em ordem (sem apojaturas nem ligadas)."""
    with zipfile.ZipFile(io.BytesIO(mxl)) as z:
        nomes = [n for n in z.namelist()
                 if not n.startswith("META-INF") and n.endswith((".xml", ".musicxml"))]
        raiz = ET.fromstring(z.read(nomes[0]))
    topo: dict[Fraction, int] = {}
    for parte in raiz.findall("part"):
        base, divisoes = Fraction(0), 1
        for compasso in parte.findall("measure"):
            t = fim = inicio = Fraction(0)
            for e in compasso:
                if e.tag == "attributes" and e.find("divisions") is not None:
                    divisoes = int(e.findtext("divisions"))
                elif e.tag in ("backup", "forward"):
                    d = Fraction(int(e.findtext("duration")), divisoes)
                    t += d if e.tag == "forward" else -d
                elif e.tag == "note" and e.find("grace") is None:
                    if e.find("chord") is None:
                        inicio = t
                        t += Fraction(int(e.findtext("duration")), divisoes)
                    p = e.find("pitch")
                    if p is not None and all(x.get("type") != "stop" for x in e.findall("tie")):
                        altura = (12 * (int(p.findtext("octave")) + 1)
                                  + _PASSOS[p.findtext("step").strip()]
                                  + int(float(p.findtext("alter") or 0)))
                        topo[base + inicio] = max(altura, topo.get(base + inicio, 0))
                fim = max(fim, t)
            base += fim
    return [topo[t] for t in sorted(topo)]


def trechos(linha: list[int]) -> set[tuple[int, ...]]:
    iv = [b - a for a, b in zip(linha, linha[1:])]
    janelas = (tuple(iv[i:i + TRECHO]) for i in range(len(iv) - TRECHO + 1))
    return {j for j in janelas if len(set(j)) >= VARIEDADE}


def comparar(obras: dict[str, set]) -> list[tuple[str, str, float]]:
    """Os pares (a, b, score) com score >= MIN_SCORE, com a < b, em ordem."""
    onde: dict[tuple, list[str]] = defaultdict(list)
    for h in sorted(obras):
        if len(obras[h]) >= MIN_TRECHOS:
            for t in obras[h]:
                onde[t].append(h)
    comuns: Counter = Counter()
    for hs in onde.values():
        if 2 <= len(hs) <= MAX_OBRAS:
            comuns.update(combinations(hs, 2))
    pares = [(a, b, round(n / min(len(obras[a]), len(obras[b])), 3))
             for (a, b), n in comuns.items()]
    return sorted(p for p in pares if p[2] >= MIN_SCORE)


def _uma(item: tuple[str, Path, int, int]) -> tuple[str, set | None]:
    h, fatia, off, tamanho = item
    with open(fatia, "rb") as f:
        f.seek(off)
        mxl = f.read(tamanho)
    try:
        return h, trechos(linha_aguda(mxl))
    except (ET.ParseError, zipfile.BadZipFile, ValueError, TypeError, KeyError, IndexError):
        return h, None


def ler_obras(out: Path) -> Iterable[tuple[str, Path, int, int]]:
    with open(out / "entries.csv", newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["kind"] == "mxl":
                yield r["hash"], out / r["shard"], int(r["data_offset"]), int(r["size"])


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Acha partituras semelhantes pelas notas (D29).")
    ap.add_argument("--out", type=Path, required=True, help="pasta com entries.csv e as fatias")
    out = ap.parse_args(argv).out.expanduser()
    with Pool() as pool:
        lidas = dict(pool.imap_unordered(_uma, ler_obras(out), chunksize=20))
    ruins = sorted(h for h, t in lidas.items() if t is None)
    if ruins:
        print(f"  ilegíveis, ficam sem comparação: {len(ruins)}, ex.: {ruins[0]}")
    pares = comparar({h: t for h, t in lidas.items() if t is not None})
    with open(out / "semelhantes.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["a", "b", "score"])
        w.writerows(pares)
    com = {h for a, b, _ in pares for h in (a, b)}
    print(f"semelhantes.csv: {len(pares)} pares, {len(com)} de {len(lidas)} obras com semelhante")
    return 0


if __name__ == "__main__":
    sys.exit(main())
