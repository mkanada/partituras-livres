#!/usr/bin/env python3
"""Passo 19, tarefa 2: seleciona as partituras de piano do Mutopia e prepara a medição.

Uso:
    python3 tool/mutopia_piano.py --out dist/

Lê dist/mutopia.csv e dist/mutopia/<id>.mxl (de tool/mutopia.py) e grava:
    dist/mutopia-piano.csv           colunas de piano.csv (`hash` = `mutopia-<id>[-<n>]`)
    dist/mutopia-piano-fora.csv      as barradas, com o motivo
    dist/medir-mutopia/musicxml/     o XML de cada uma, para tool/medir

Regra (menos rígida que a do PDMX, só para esta fonte, em que o instrumento é
declarado: "for Piano", "for Harpsichord, Piano"): uma parte com duas pautas e 8 notas
ou mais na pauta 2, de 4 a 200 compassos. **Não exige clave de sol e de fá**; o PDMX
exige porque lá a regra também tira os hinos (D15). Peça de quatro mãos (quatro pautas),
voz + piano (três) e peça de uma pauta só ficam fora. Peça de método (coluna `metodo`) dispensa
o mínimo de notas e de compassos.
"""

from __future__ import annotations

import argparse
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import select_piano as sp  # noqa: E402

COLUNAS = ["hash", "title", "composer", "compassos", "letra", "cifra", "dedup", "notas_pauta2"]
COLUNAS_FORA = ["hash", "title", "motivo"]


def motivo_de_saida(analise: sp.Analise, de_metodo: bool = False) -> str:
    """Vazio se a partitura é de piano para esta fonte; senão, o motivo de ficar fora.
    Peça de um método (escolhida à mão) só precisa de uma parte com duas pautas: há
    prelúdios de poucos compassos e com poucas notas na mão esquerda."""
    if len(analise.partes) != 1:
        return f"{len(analise.partes)} partes"
    parte = analise.partes[0]
    if parte.pautas != 2:
        return f"{parte.pautas} pautas"
    if de_metodo:
        return ""
    if parte.notas_pauta2 < sp.MIN_NOTAS_PAUTA2:
        return "poucas notas na pauta 2"
    if not sp.compassos_validos(parte.medidas):
        return "compassos fora de 4 a 200"
    return ""


def selecionar(out: Path) -> tuple[list[dict], list[dict]]:
    destino = out / "medir-mutopia" / "musicxml"
    destino.mkdir(parents=True, exist_ok=True)
    piano: list[dict] = []
    fora: list[dict] = []
    with open(out / "mutopia.csv", newline="", encoding="utf-8") as f:
        linhas = list(csv.DictReader(f))
    for l in linhas:
        ident = l["id"]
        xml = sp.xml_do_mxl((out / "mutopia" / f"{ident}.mxl").read_bytes())
        analise = sp.analisa_xml(xml)
        motivo = motivo_de_saida(analise, bool(l.get("metodo")))
        if motivo:
            fora.append({"hash": ident, "title": l["titulo"], "motivo": motivo})
            continue
        (destino / f"{ident}.musicxml").write_bytes(xml)
        parte = analise.partes[0]
        piano.append({
            "hash": ident, "title": l["titulo"], "composer": l["compositor"],
            "compassos": parte.medidas, "letra": int(analise.letra),
            "cifra": int(analise.cifra),
            "dedup": 1,  # a marcação de duplicata vem depois (mutopia_duplicatas)
            "notas_pauta2": parte.notas_pauta2,
        })
    return piano, fora


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", type=Path, default=Path("dist"))
    args = p.parse_args(argv)
    piano, fora = selecionar(args.out)
    sp.gravar_csv(piano, COLUNAS, args.out / "mutopia-piano.csv")
    sp.gravar_csv(fora, COLUNAS_FORA, args.out / "mutopia-piano-fora.csv")
    print(f"piano: {len(piano)}; fora: {len(fora)}")
    for m in sorted({r['motivo'] for r in fora}):
        print(f"  {m}: {sum(1 for r in fora if r['motivo'] == m)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
