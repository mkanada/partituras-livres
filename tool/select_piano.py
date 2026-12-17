#!/usr/bin/env python3
"""Passo 06: selecionar as obras de piano (D11) e gravar dist/piano.csv.

Uso:
    python3 tool/select_piano.py --src ~/dados/pdmx --out dist/
    python3 tool/select_piano.py --out dist/ --amostra 50 --semente 1

--src       pasta com PDMX.csv (passo 02)
--out       pasta com entries.csv e as fatias mxl-*.zip (passo 03). Grava piano.csv
--workers   processos para ler os MXL (padrão: 4)
--amostra   em vez de gravar, sorteia N obras de piano.csv para conferir
            (dist/piano-amostra.csv: claves e altura média de cada pauta)

Filtros, nesta ordem (docs/plano/06):
1. subset:no_license_conflict == True (D1).
2. Tem MXL (36 obras do filtro não têm arquivo).
3. tracks só com programa 0, o piano: "0", "0-0", "0-0-0"… (não "0-52", "19").
4. No MXL: uma única parte, com duas pautas (<staves>2</staves>), 8 notas ou
   mais na pauta 2 (<staff>2</staff>, sem pausas) e claves de sol na pauta 1 e
   de fá na pauta 2 (a pauta dupla do piano; hinos a quatro vozes costumam
   ter duas claves de sol ou de fá).
5. Escrita de piano, e não canto ou coral, pela textura (tool/piano_style.py).
   As obras tiradas aqui vão para piano-fora.csv, com o motivo.
6. De 4 a 200 compassos: contados pelos <measure> do MXL (não pelo
   song_length.bars do CSV, que erra em obras longas e curtas).

Hinos a quatro vozes (SATB em duas pautas) são tirados pelo nome do
instrumento: "Grand Piano", o nome da parte nesse conjunto de hinos (ver
docs/plano/06). A obra do hino nacional austríaco, que se chama "Piano",
continua dentro. Obras com duas partes em que uma tem pauta dupla (melodia + piano, quatro mãos)
ficam fora por padrão; são contadas à parte.

As duplicatas ficam (subset:deduplicated vai na coluna `dedup`; o app filtra).
"""

from __future__ import annotations

import argparse
import csv
import io
import os
import random
import sys
import zipfile
import zlib
import xml.etree.ElementTree as ET
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

import build_index as bi  # noqa: E402  (ler_entries, listar_fatias, Fatia)
import piano_style  # noqa: E402  (escrita de piano x canto/coral)

NA = "NA"
PROGRAMA_PIANO = "0"
MIN_NOTAS_PAUTA2 = 8
MIN_COMPASSOS = 4
MAX_COMPASSOS = 200
COLUNAS_PIANO = ["hash", "title", "composer", "compassos", "letra", "cifra", "dedup", "notas_pauta2"]
COLUNAS_FORA = ["hash", "title", "motivo"]
COLUNAS_AMOSTRA = [
    "hash", "title", "composer", "compassos", "letra", "cifra",
    "clave_pauta1", "clave_pauta2", "altura_media_pauta1", "altura_media_pauta2",
    "indicio_piano",
]
# Semitons de cada nota natural, a partir de C
NOME_HINO = "Grand Piano"  # <part-name> dos hinos a quatro vozes deste conjunto
SEMITONS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

csv.field_size_limit(10**9)


# ---------------------------------------------------------------- CSV (PDMX.csv)

def so_programa_piano(tracks: str) -> bool:
    """True se todas as trilhas usam o programa 0 (piano). "NA" e vazio: False."""
    partes = tracks.strip().split("-")
    return bool(tracks.strip()) and all(p == PROGRAMA_PIANO for p in partes)


def compassos_validos(n: int) -> bool:
    return MIN_COMPASSOS <= n <= MAX_COMPASSOS


def _valor(linha: dict, chave: str) -> str:
    """Valor do CSV; "NA" vira vazio."""
    v = (linha.get(chave) or "").strip()
    return "" if v == NA else v


# ---------------------------------------------------------------- MusicXML

@dataclass
class Parte:
    pautas: int = 1          # valor de <staves> da parte (1 se ausente)
    notas_pauta2: int = 0    # notas com altura em <staff>2</staff>
    medidas: int = 0        # número de <measure> da partitura (compassos)
    claves: dict[int, str] = field(default_factory=dict)  # pauta -> sinal da clave

@dataclass
class Analise:
    partes: list[Parte] = field(default_factory=list)
    nome_parte: str = ""     # <part-name> do instrumento (primeiro da partitura)
    letra: bool = False      # alguma <lyric>
    cifra: bool = False      # alguma <harmony> (cifra)
    motivo: str = ""         # por que não é escrita de piano (só se passar em e_piano)


def _nome(tag: str) -> str:
    """Nome da tag sem o namespace, se houver."""
    return tag.rsplit("}", 1)[-1]


def caminho_xml(zf: zipfile.ZipFile) -> str:
    """Caminho da partitura dentro do MXL: o rootfile do container.xml ou o primeiro .xml."""
    nomes = zf.namelist()
    if "META-INF/container.xml" in nomes:
        raiz = ET.fromstring(zf.read("META-INF/container.xml"))
        for e in raiz.iter():
            if _nome(e.tag) == "rootfile" and e.get("full-path"):
                return e.get("full-path")
    for n in nomes:
        if n.lower().endswith((".xml", ".musicxml")) and not n.startswith("META-INF/"):
            return n
    raise ValueError("MXL sem partitura XML")


def xml_do_mxl(dados: bytes) -> bytes:
    with zipfile.ZipFile(io.BytesIO(dados)) as zf:
        return zf.read(caminho_xml(zf))


def _grupos_de_partes(raiz: ET.Element) -> list[list[ET.Element]]:
    """Cada parte da partitura, como lista de elementos (um só, ou vários se timewise)."""
    if _nome(raiz.tag) == "score-timewise":
        grupos: dict[str, list[ET.Element]] = {}
        for medida in raiz:
            if _nome(medida.tag) != "measure":
                continue
            for parte in medida:
                if _nome(parte.tag) == "part":
                    grupos.setdefault(parte.get("id", ""), []).append(parte)
        return list(grupos.values())
    return [[p] for p in raiz if _nome(p.tag) == "part"]


def _pauta_da_nota(nota: ET.Element) -> str:
    for f in nota:
        if _nome(f.tag) == "staff" and f.text:
            return f.text.strip()
    return "1"  # sem <staff>, a nota é da pauta 1


def _tem_altura(nota: ET.Element) -> bool:
    return any(_nome(f.tag) == "pitch" for f in nota)


def analisa_xml(xml: bytes) -> Analise:
    raiz = ET.fromstring(xml)
    analise = Analise()
    timewise = _nome(raiz.tag) == "score-timewise"
    analise.nome_parte = next(
        ((e.text or "").strip() for e in raiz.iter() if _nome(e.tag) == "part-name"), "")
    medidas_raiz = sum(1 for m in raiz if _nome(m.tag) == "measure")
    for elementos in _grupos_de_partes(raiz):
        parte = Parte()
        # partwise: os compassos são os <measure> da parte; timewise: os do topo
        parte.medidas = medidas_raiz if timewise else sum(
            1 for m in elementos[0] if _nome(m.tag) == "measure")
        for el in elementos:
            for e in el.iter():
                nome = _nome(e.tag)
                if nome == "staves" and e.text and e.text.strip().isdigit():
                    parte.pautas = max(parte.pautas, int(e.text))
                elif nome == "note" and _tem_altura(e) and _pauta_da_nota(e) == "2":
                    parte.notas_pauta2 += 1
                elif nome == "clef":
                    sinal = next((f for f in e if _nome(f.tag) == "sign"), None)
                    if sinal is not None and sinal.text:
                        parte.claves.setdefault(int(e.get("number", "1")), sinal.text.strip())
                elif nome == "lyric":
                    analise.letra = True
                elif nome == "harmony":
                    analise.cifra = True
        analise.partes.append(parte)
    return analise


def e_estrutura_piano(analise: Analise) -> bool:
    """Passo 06, filtro 4: uma parte, duas pautas, 8 notas ou mais na pauta 2."""
    return (
        len(analise.partes) == 1
        and analise.partes[0].pautas == 2
        and analise.partes[0].notas_pauta2 >= MIN_NOTAS_PAUTA2
    )


def tem_claves_de_piano(analise: Analise) -> bool:
    """Passo 06, filtro 4 (cont.): sol na pauta 1 e fá na pauta 2 (grande pauta)."""
    claves = analise.partes[0].claves
    return claves.get(1) == "G" and claves.get(2) == "F"


def e_hino(analise: Analise) -> bool:
    """Hino a quatro vozes deste conjunto: a parte se chama "Grand Piano" (docs/plano/06)."""
    return analise.nome_parte == NOME_HINO


def e_piano(analise: Analise) -> bool:
    return e_estrutura_piano(analise) and tem_claves_de_piano(analise) and not e_hino(analise)


def tem_pauta_dupla_em_varias_partes(analise: Analise) -> bool:
    """Obra com duas partes em que uma tem pauta dupla (melodia + piano): fica fora."""
    return len(analise.partes) > 1 and any(p.pautas == 2 for p in analise.partes)


def _altura_midi(nota: ET.Element) -> float | None:
    """Altura aproximada (semitons) de uma nota; para comparar pautas, não para tocar."""
    pitch = next((f for f in nota if _nome(f.tag) == "pitch"), None)
    if pitch is None:
        return None
    campos = {_nome(f.tag): (f.text or "").strip() for f in pitch}
    try:
        passo = SEMITONS[campos["step"]]
        oitava = int(campos["octave"])
        alter = int(float(campos.get("alter", "0") or "0"))
    except (KeyError, ValueError):
        return None
    return oitava * 12 + passo + alter


def resumo_pautas(xml: bytes) -> dict[str, object]:
    """Para a amostra: clave e altura média de cada pauta da primeira parte."""
    raiz = ET.fromstring(xml)
    grupos = _grupos_de_partes(raiz)
    if not grupos:
        return {}
    claves: dict[int, str] = {}
    somas: dict[int, list[float]] = {}
    for el in grupos[0]:
        for e in el.iter():
            nome = _nome(e.tag)
            if nome == "clef":
                num = int(e.get("number", "1"))
                sinal = next((f for f in e if _nome(f.tag) == "sign"), None)
                if sinal is not None and sinal.text:
                    claves.setdefault(num, sinal.text.strip())
            elif nome == "note" and _tem_altura(e):
                alt = _altura_midi(e)
                if alt is not None:
                    somas.setdefault(int(_pauta_da_nota(e)), []).append(alt)
    resumo: dict[str, object] = {}
    for num in (1, 2):
        resumo[f"clave_pauta{num}"] = claves.get(num, "")
        notas = somas.get(num, [])
        resumo[f"altura_media_pauta{num}"] = round(sum(notas) / len(notas), 1) if notas else ""
    return resumo


# ---------------------------------------------------------------- leitura das fatias

def _analisa_fatia(tarefa: tuple[str, list[tuple[str, int, int, int]]]):
    """Lê os MXL de uma fatia por posição (como o app), confere CRC-32 e analisa."""
    caminho, itens = tarefa
    saida = []
    with open(caminho, "rb") as f:
        for h, off, tam, crc in itens:
            f.seek(off)
            dados = f.read(tam)
            if len(dados) != tam or zlib.crc32(dados) != crc:
                saida.append((h, None, "posição ou CRC-32 não confere"))
                continue
            try:
                xml = xml_do_mxl(dados)
                analise = analisa_xml(xml)
                if e_piano(analise):
                    analise.motivo = piano_style.motivo_nao_piano(piano_style.tracos(xml))
                saida.append((h, analise, None))
            except (ValueError, KeyError, zipfile.BadZipFile, ET.ParseError) as e:
                saida.append((h, None, f"{type(e).__name__}: {e}"))
    return saida


def _tarefas(out_dir: Path, fatias: dict[str, bi.Fatia]):
    """Agrupa os MXL por fatia, em ordem de posição, para uma leitura sequencial."""
    por_fatia: dict[int, list[tuple[str, int, int, int]]] = {}
    for h, f in fatias.items():
        por_fatia.setdefault(f.shard, []).append((h, f.off, f.len, f.crc))
    nomes = bi.listar_fatias(out_dir, "mxl")
    return [
        (str(out_dir / nomes[n]), sorted(itens, key=lambda t: t[1]))
        for n, itens in sorted(por_fatia.items())
    ]


# ---------------------------------------------------------------- principal

def selecionar(src: Path, out_dir: Path, workers: int) -> tuple[list[dict], list[dict], Counter]:
    """Aplica os filtros: linhas de piano.csv, de piano-fora.csv e contagens por etapa."""
    cont: Counter = Counter()
    candidatas: dict[str, dict] = {}  # hash -> linha do PDMX.csv
    with open(src / "PDMX.csv", newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha["subset:no_license_conflict"] != "True":
                continue
            cont["1 no_license_conflict"] += 1
            if linha["mxl"] == NA:
                continue
            cont["2 com MXL"] += 1
            if not so_programa_piano(linha["tracks"]):
                continue
            cont["3 só programa 0 (piano)"] += 1
            # coluna mxl: ./mxl/1/11/<hash>.mxl
            candidatas[Path(linha["mxl"]).stem] = linha

    fatias_mxl = bi.ler_entries(out_dir / "entries.csv", {
        "mxl": len(bi.listar_fatias(out_dir, "mxl")),
        "mid": len(bi.listar_fatias(out_dir, "mid")),
    })
    fatias = {h: arquivos["mxl"] for h, arquivos in fatias_mxl.items()
              if h in candidatas and "mxl" in arquivos}
    cont["sem entrada no entries.csv"] = len(candidatas) - len(fatias)

    analises: dict[str, Analise] = {}
    erros: list[tuple[str, str]] = []
    with ProcessPoolExecutor(max_workers=workers) as pool:
        for resultados in pool.map(_analisa_fatia, _tarefas(out_dir, fatias)):
            for h, analise, erro in resultados:
                if erro is None:
                    analises[h] = analise
                else:
                    erros.append((h, erro))
    cont["erros de leitura do MXL"] = len(erros)

    piano: list[dict] = []
    fora: list[dict] = []
    for h, analise in analises.items():
        linha = candidatas[h]
        if len(analise.partes) == 2 and tem_pauta_dupla_em_varias_partes(analise):
            cont["duas partes com pauta dupla (fora)"] += 1
        if not e_estrutura_piano(analise):
            continue
        cont["4 uma parte, duas pautas, 8+ notas na pauta 2"] += 1
        if not tem_claves_de_piano(analise):
            continue
        cont["4b … e claves de sol e fá"] += 1
        if e_hino(analise):
            cont["4x hinos (\"Grand Piano\"), fora"] += 1
            continue
        cont["4c … e não é hino"] += 1
        dedup = linha["subset:deduplicated"] == "True"
        if dedup:
            cont["4d … e sem duplicatas"] += 1
        compassos = analise.partes[0].medidas
        if not compassos_validos(compassos):
            continue
        titulo = _valor(linha, "title") or _valor(linha, "song_name") or h[:12]
        if analise.motivo:
            cont[f"5x {analise.motivo}, fora"] += 1
            fora.append({"hash": h, "title": titulo, "motivo": analise.motivo})
            continue
        cont["5 de 4 a 200 compassos e escrita de piano"] += 1
        if dedup:
            cont["5a … e sem duplicatas"] += 1
        piano.append({
            "hash": h,
            "title": titulo,
            "composer": _valor(linha, "composer_name"),
            "compassos": compassos,
            "letra": int(analise.letra),
            "cifra": int(analise.cifra),
            "dedup": int(dedup),
            "notas_pauta2": analise.partes[0].notas_pauta2,
        })
    if erros:
        for h, motivo in erros[:20]:
            print(f"  erro em {h}: {motivo}", file=sys.stderr)
    piano.sort(key=lambda r: r["hash"])
    fora.sort(key=lambda r: r["hash"])
    return piano, fora, cont


def gravar_csv(linhas: list[dict], colunas: list[str], destino: Path) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    tmp = destino.with_suffix(".csv.tmp")
    with open(tmp, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=colunas)
        w.writeheader()
        w.writerows(linhas)
    os.replace(tmp, destino)


def amostrar(out_dir: Path, n: int, semente: int) -> Path:
    """Sorteia n obras de piano.csv e grava as claves e alturas de cada pauta."""
    with open(out_dir / "piano.csv", newline="", encoding="utf-8") as f:
        linhas = list(csv.DictReader(f))
    escolhidas = sorted(random.Random(semente).sample(linhas, n), key=lambda r: r["hash"])
    fatias = bi.ler_entries(out_dir / "entries.csv", {
        "mxl": len(bi.listar_fatias(out_dir, "mxl")),
        "mid": len(bi.listar_fatias(out_dir, "mid")),
    })
    nomes = bi.listar_fatias(out_dir, "mxl")
    destino = out_dir / "piano-amostra.csv"
    with open(destino, "w", newline="", encoding="utf-8") as out:
        w = csv.DictWriter(out, fieldnames=COLUNAS_AMOSTRA)
        w.writeheader()
        for linha in escolhidas:
            f = fatias[linha["hash"]]["mxl"]
            with open(out_dir / nomes[f.shard], "rb") as arq:
                arq.seek(f.off)
                dados = arq.read(f.len)
            resumo = resumo_pautas(xml_do_mxl(dados))
            indicio = (
                resumo.get("clave_pauta1") == "G"
                and resumo.get("clave_pauta2") == "F"
                and isinstance(resumo.get("altura_media_pauta1"), float)
                and isinstance(resumo.get("altura_media_pauta2"), float)
                and resumo["altura_media_pauta2"] < resumo["altura_media_pauta1"]
            )
            w.writerow({
                **{k: linha[k] for k in ("hash", "title", "composer", "compassos", "letra", "cifra")},
                **resumo,
                "indicio_piano": int(bool(indicio)),
            })
    return destino


def _imprimir_contagens(cont: Counter) -> None:
    print("Contagens (comparar com docs/plano/06-selecionar-piano.md):")
    for chave in sorted(cont):
        print(f"  {chave}: {cont[chave]:,}".replace(",", "."))


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--src", type=Path, default=Path("~/dados/pdmx").expanduser())
    p.add_argument("--out", type=Path, default=Path("dist"))
    p.add_argument("--workers", type=int, default=4)
    p.add_argument("--amostra", type=int, default=0)
    p.add_argument("--semente", type=int, default=1)
    args = p.parse_args(argv)

    if args.amostra:
        destino = amostrar(args.out, args.amostra, args.semente)
        print(f"Amostra de {args.amostra} obras gravada em {destino}")
        return 0

    piano, fora, cont = selecionar(args.src, args.out, args.workers)
    gravar_csv(piano, COLUNAS_PIANO, args.out / "piano.csv")
    gravar_csv(fora, COLUNAS_FORA, args.out / "piano-fora.csv")
    sem_dup = sum(1 for r in piano if r["dedup"])
    letra_dup = sum(1 for r in piano if r["dedup"] and r["letra"])
    _imprimir_contagens(cont)
    print(f"piano.csv: {len(piano):,} obras, das quais {sem_dup:,} sem duplicatas".replace(",", "."))
    print(f"  com letra (sem duplicatas): {letra_dup:,}".replace(",", "."))
    print(f"  gravado em {args.out / 'piano.csv'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
