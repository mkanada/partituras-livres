#!/usr/bin/env python3
"""Passo 19, tarefa 2: marca as peças do Mutopia que já existem no PDMX.

Uso:
    python3 tool/mutopia_duplicatas.py --out dist/

Compara dist/mutopia-piano.csv com dist/piano.csv (só as do PDMX sem duplicata) por
**compositor e opus/catálogo**: o sobrenome do compositor do Mutopia tem de aparecer no
compositor ou no título da obra do PDMX, e o opus (BWV 846, K. 545, Op. 28 nº 17…),
inteiro, no título. Opus repetido em várias partituras do Mutopia (vários movimentos,
prelúdio e fuga) não é comparado. Peça sem opus no Mutopia nunca é marcada (títulos não bastam).
Regrava `dedup` em mutopia-piano.csv: 0 = já existe no PDMX; 1 = só existe aqui
(mesmo sentido da coluna do PDMX: 1 = fica na lista "sem duplicatas"). Grava
dist/mutopia-duplicatas.csv (peça, obra do PDMX) para conferir à vista.
"""

from __future__ import annotations

import argparse
import csv
import re
import sys
import unicodedata
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import select_piano as sp  # noqa: E402


def _plano(texto: str) -> str:
    sem = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode()
    return sem.lower()


def sobrenome(compositor: str) -> str:
    """'by J. S. Bach (1685–1750)' -> 'bach'."""
    nome = re.sub(r"\(.*", "", compositor)
    nome = re.sub(r"^\s*by\s+", "", nome.strip(), flags=re.I)
    partes = _plano(nome).split()
    return partes[-1] if partes else ""


def chave_opus(opus: str) -> str:
    """'Op. 28, No. 17' -> 'op28no17'; 'BWV 846' -> 'bwv846'; vazio se não há número."""
    t = _plano(opus)
    t = re.sub(r"\bopus\b", "op", t)
    t = re.sub(r"\b(?:kv|k)\b", "k", t)
    t = re.sub(r"\b(?:number|nr|n°|no)\b\.?", "no", t)
    t = re.sub(r"n\s*°|n\s*º", "no", t)
    t = re.sub(r"[^a-z0-9]", "", t)
    return t if re.search(r"\d", t) else ""


def _titulo_plano(titulo: str) -> str:
    t = _plano(titulo)
    t = re.sub(r"\b(?:opus|op)\b\.?", "op", t)
    t = re.sub(r"\b(?:kv|k)\b\.?", "k", t)
    t = re.sub(r"\b(?:number|nr|no)\b\.?|n\s*[°º]", "no", t)
    return re.sub(r"[^a-z0-9]", "", t)


def casa(chave: str, titulo_plano: str) -> bool:
    """A chave inteira no título, sem ser prefixo de um número maior nem de um 'nº' que
    a chave não tem (op28 não casa com op28no17 nem com op280)."""
    if not chave:
        return False
    termina_em_no = re.search(r"no\d+$", chave) is not None
    padrao = re.escape(chave) + r"(?!\d)" + ("" if termina_em_no else r"(?!no\d)")
    return re.search(r"(?<![a-z0-9])" + padrao, titulo_plano) is not None or \
        re.search(r"(?<![0-9])" + padrao, titulo_plano) is not None and chave[0].isalpha()


def achar_duplicatas(mutopia: list[dict], opus_de: dict[str, str], pdmx: list[dict]) -> dict[str, str]:
    """{id do Mutopia: hash do PDMX} das peças que já existem no PDMX."""
    pdmx_plano = [(p["hash"], _plano(p["composer"]) + " " + _plano(p["title"]),
                   _titulo_plano(p["title"])) for p in pdmx]
    achadas: dict[str, str] = {}
    # Opus que o Mutopia usa em mais de uma partitura é obra de vários movimentos (ou
    # prelúdio e fuga): casar com um título do PDMX marcaria um movimento solto como cópia.
    repetidas = {c for c, n in Counter(
        (sobrenome(m["composer"]), chave_opus(opus_de.get(m["hash"], ""))) for m in mutopia
    ).items() if n > 1}
    for m in mutopia:
        chave = chave_opus(opus_de.get(m["hash"], ""))
        nome = sobrenome(m["composer"])
        if not chave or not nome or (nome, chave) in repetidas:
            continue
        for h, quem, titulo in pdmx_plano:
            if nome in quem and casa(chave, titulo):
                achadas[m["hash"]] = h
                break
    return achadas


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", type=Path, default=Path("dist"))
    args = p.parse_args(argv)
    ler = lambda c: list(csv.DictReader(open(c, newline="", encoding="utf-8")))  # noqa: E731
    mutopia = ler(args.out / "mutopia-piano.csv")
    opus_de = {r["id"]: r["opus"] for r in ler(args.out / "mutopia.csv")}
    pdmx = [r for r in ler(args.out / "piano.csv") if r["dedup"] == "1"]
    achadas = achar_duplicatas(mutopia, opus_de, pdmx)
    titulos = {r["hash"]: r["title"] for r in pdmx}
    for m in mutopia:
        m["dedup"] = 0 if m["hash"] in achadas else 1
    sp.gravar_csv(mutopia, sp.COLUNAS_PIANO, args.out / "mutopia-piano.csv")
    sp.gravar_csv(
        [{"hash": k, "title": next(m["title"] for m in mutopia if m["hash"] == k),
          "pdmx_hash": v, "pdmx_title": titulos[v]} for k, v in sorted(achadas.items())],
        ["hash", "title", "pdmx_hash", "pdmx_title"], args.out / "mutopia-duplicatas.csv")
    print(f"{len(achadas)} de {len(mutopia)} já existem no PDMX; {len(mutopia) - len(achadas)} só aqui")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
