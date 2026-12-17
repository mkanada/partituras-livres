#!/usr/bin/env python3
"""Passo 07: descompacta o MusicXML de cada obra de piano.csv para a medição.

Uso:
    python3 tool/extrai_xml.py --out dist/

--out       pasta com entries.csv e as fatias mxl-*.zip (passo 03) e com
            piano.csv (passo 06). Grava dist/medir/musicxml/<hash>.musicxml

Lê cada MXL pela posição e CRC-32 de entries.csv (como o app), tira o XML de
dentro do .mxl (o arquivo que o Verovio carrega) e não o interpreta. Obra que
já tem o XML gravado não é lida de novo. Erros vão para
dist/medir/extrai-erros.txt, e a passada segue.
"""

from __future__ import annotations

import argparse
import csv
import sys
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_index as bi  # noqa: E402
from select_piano import xml_do_mxl  # noqa: E402


def hashes_do_piano(caminho: Path) -> list[str]:
    with open(caminho, newline="", encoding="utf-8") as f:
        return [linha["hash"] for linha in csv.DictReader(f)]


def extrair(out_dir: Path) -> tuple[int, int, int]:
    """Devolve (gravados, já existiam, erros)."""
    destino = out_dir / "medir" / "musicxml"
    destino.mkdir(parents=True, exist_ok=True)
    hashes = hashes_do_piano(out_dir / "piano.csv")
    fatias = bi.ler_entries(out_dir / "entries.csv", {
        "mxl": len(bi.listar_fatias(out_dir, "mxl")),
        "mid": len(bi.listar_fatias(out_dir, "mid")),
    })
    nomes = bi.listar_fatias(out_dir, "mxl")
    gravados = existiam = 0
    erros: list[str] = []
    for h in hashes:
        alvo = destino / f"{h}.musicxml"
        if alvo.exists():
            existiam += 1
            continue
        f = fatias.get(h, {}).get("mxl")
        if f is None:
            erros.append(f"{h}: sem MXL no entries.csv")
            continue
        with open(out_dir / nomes[f.shard], "rb") as fp:
            fp.seek(f.off)
            dados = fp.read(f.len)
        if len(dados) != f.len or zlib.crc32(dados) != f.crc:
            erros.append(f"{h}: posição ou CRC-32 não confere")
            continue
        try:
            xml = xml_do_mxl(dados)
        except (zipfile.BadZipFile, KeyError, ValueError) as e:
            erros.append(f"{h}: {type(e).__name__}: {e}")
            continue
        alvo.write_bytes(xml)
        gravados += 1
    if erros:
        (out_dir / "medir").mkdir(exist_ok=True)
        (out_dir / "medir" / "extrai-erros.txt").write_text("\n".join(erros) + "\n", encoding="utf-8")
    return gravados, existiam, len(erros)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", type=Path, default=Path("dist"))
    args = p.parse_args(argv)
    gravados, existiam, erros = extrair(args.out)
    print(f"XML gravados: {gravados}; já existiam: {existiam}; erros: {erros}")
    return 1 if erros else 0


if __name__ == "__main__":
    raise SystemExit(main())
