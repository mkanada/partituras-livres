#!/usr/bin/env python3
"""Plano 22, passo 07: lote das peças do piano-midi.de (MIDI como fonte).

Uso, a partir da raiz do projeto (converter e admitir precisam do venv do piloto):
  dist/piloto-midi/venv/bin/python tool/pianomidi.py lista --out dist/pianomidi
  dist/piloto-midi/venv/bin/python tool/pianomidi.py converter --out dist/pianomidi
  dist/piloto-midi/venv/bin/python tool/pianomidi.py admitir --out dist/pianomidi
  python3 tool/pianomidi.py xml --out dist/pianomidi
  dist/piloto-midi/venv/bin/python tool/pianomidi.py conferir --out dist/dados-v4

lista      OUT/lista.csv: arquivo,compositor,titulo
converter  OUT/mxl/<arquivo>.mxl, .musicxml e pm-<arquivo>.mxl (tool/midi_partitura.converter),
           OUT/mid/<arquivo>.mid (cópia do MIDI), OUT/_resultado.csv (o dict de cada peça).
           Retomável: pula as que já têm XML, MIDI e linha sem erro.
admitir    grava OUT.csv (dist/pianomidi.csv) com as aceitas e acrescenta a
           OUT/_resultado.csv o veredito e o motivo de quem ficou de fora.
xml        OUT/musicxml/<id>.musicxml: a partitura de cada aceita (OUT.csv), tirada de
           OUT/mxl/<id>.mxl como tool/extrai_xml.py faz (passo 08; só biblioteca padrão).
conferir   (passo 11) OUT é o dados-v4: confere o index.sqlite, as contagens por fonte (PDMX e
           Mutopia iguais às do dist/index.sqlite), as piano-midi.de contra o pianomidi.csv e
           5 obras lidas por faixa das fatias (CRC32 e conteúdo). Sai com OK ou com erro.

O XML sai em duas versões: `<arquivo>.mxl` (chpn-p19.mxl), com as durações do MIDI, que
regua/medir.py e tool/midi_partitura_comparar.py acham pelo nome do MIDI, e `pm-<arquivo>.mxl` (o
`id` do CSV), a do catálogo, em que a nota curta seguida de silêncio vira figura cheia com
staccato (D22). As duas têm os mesmos ataques, ou a peça sai com erro.

Filtro de peças (decisão do arquiteto após a parada no 07): sem `*_format*.mid` (todas, inclusive
_format4, _format5 e scn68_12_format) e sem `bk_xmas*`: 332 peças.
- A tabela de compositores é tool/pianomidi_compositores.csv, pelo prefixo de letras do nome.
- Sem limite de compassos nesta fonte: só peça sem compasso sai.
"""
from __future__ import annotations

import argparse
import csv
import fnmatch
import importlib.util
import multiprocessing
import os
import random
import re
import shutil
import sqlite3
import sys
import xml.etree.ElementTree as ET
import zipfile
import zlib
from fractions import Fraction
from pathlib import Path

TOOL = Path(__file__).resolve().parent
RAIZ = TOOL.parent
sys.path.insert(0, str(TOOL))

COMPOSITORES = TOOL / "pianomidi_compositores.csv"
REGUA = RAIZ / "docs/plano/22-midi-como-fonte/regua/medir.py"
SRC_PADRAO = Path(os.path.expanduser("~/dados/piano-midi.de/midis"))

LICENCA = "cc-by-sa-3.0-de"
FONTE = "piano-midi.de"
URL = "http://www.piano-midi.de/"
ATRIBUICAO = "Bernd Krueger, piano-midi.de, CC BY-SA 3.0 DE. Partitura gerada automaticamente do MIDI."
FIDELIDADE_MINIMA = 0.95  # o mesmo LIMITE_ACEITE de regua/medir.py
LIMITE_FUSAS = 1000  # mais que isso é execução humana (decisão do arquiteto, passo 07)
PASSO = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
CAMPOS_REGUA = ("compassos_fechados", "clave_ok", "armadura_igual_meta", "vozes_max_2")
COLUNAS_CSV = ["id", "arquivo", "titulo", "compositor", "compassos", "notas",
               "licenca", "fonte", "url", "atribuicao"]

_regua = None  # regua/medir.py, carregado uma vez (antes do Pool, para os processos herdarem)


# ---------------------------------------------------------------- nomes e compositor

def nomes_das_pecas(src: Path) -> list[str]:
    """Nome sem extensão de cada peça da pasta (sem `*_format*.mid` e sem `bk_xmas*`)."""
    return sorted(f[:-4] for f in os.listdir(src)
                  if f.endswith(".mid") and not fnmatch.fnmatch(f, "*_format*.mid")
                  and not f.startswith("bk_xmas"))


def tabela_compositores(caminho: Path = COMPOSITORES) -> dict[str, str]:
    with open(caminho, newline="", encoding="utf-8") as f:
        return {linha["prefixo"].strip(): linha["compositor"].strip() for linha in csv.DictReader(f)}


def compositor_de(arquivo: str, tabela: dict[str, str]) -> str:
    """Pelo prefixo de letras do nome: `chpn-p19` -> chpn; `scn68_12` -> scn."""
    m = re.match(r"[a-z]+", arquivo)
    prefixo = m.group(0) if m else ""
    if prefixo not in tabela:
        raise KeyError(f"sem compositor para o prefixo {prefixo!r} ({arquivo})")
    return tabela[prefixo]


def titulo_de(arquivo: str, compositor: str) -> str:
    """`chpn-p19` com Chopin -> "Chopin — Chpn P19"."""
    palavras = [p for p in re.split(r"[_\-]+", arquivo) if p]
    return f"{compositor} — " + " ".join(p[:1].upper() + p[1:] for p in palavras)


def id_de(arquivo: str) -> str:
    return "pm-" + arquivo


# ---------------------------------------------------------------- CSV

def ler_csv(caminho: Path) -> list[dict]:
    if not caminho.is_file():
        return []
    with open(caminho, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def gravar_csv(caminho: Path, linhas: list[dict], colunas: list[str] | None = None) -> None:
    if colunas is None:
        colunas = []
        for linha in linhas:
            colunas += [k for k in linha if k not in colunas]
    with open(caminho, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=colunas, lineterminator="\n", extrasaction="ignore")
        w.writeheader()
        w.writerows(linhas)


# ---------------------------------------------------------------- lista

def lista(src: Path, out: Path) -> int:
    out.mkdir(parents=True, exist_ok=True)
    tabela = tabela_compositores()
    linhas = []
    for arquivo in nomes_das_pecas(src):
        comp = compositor_de(arquivo, tabela)
        linhas.append({"arquivo": arquivo, "compositor": comp, "titulo": titulo_de(arquivo, comp)})
    gravar_csv(out / "lista.csv", linhas, ["arquivo", "compositor", "titulo"])
    return len(linhas)


# ---------------------------------------------------------------- converter

def ataques(xml: bytes) -> list[tuple]:
    """(compasso, início, altura MIDI) de cada nota atacada, sem a continuação das ligaduras."""
    saida, divisoes = [], 1
    for parte in ET.fromstring(xml).iter("part"):
        for n, medida in enumerate(parte.iter("measure")):
            t = inicio = 0
            for el in medida:
                dur = int(el.findtext("duration", "0"))
                if el.tag == "attributes":
                    divisoes = int(el.findtext("divisions", "0")) or divisoes
                elif el.tag == "backup":
                    t -= dur
                elif el.tag == "forward":
                    t += dur
                elif el.tag == "note":
                    if el.find("chord") is None:
                        inicio, t = t, t + dur
                    p = el.find("pitch")
                    if p is not None and all(x.get("type") != "stop" for x in el.iter("tie")):
                        altura = (12 * (int(p.findtext("octave")) + 1) + PASSO[p.findtext("step")]
                                  + int(float(p.findtext("alter", "0"))))
                        saida.append((n, Fraction(inicio, divisoes), altura))
    return sorted(saida)


def _converter_um(tarefa):
    import midi_partitura  # music21 e mido: venv do piloto

    arquivo, src, out = tarefa
    origem = Path(src) / f"{arquivo}.mid"
    mxl = out / "mxl"
    r = midi_partitura.converter(str(origem), str(mxl))
    if "erro" not in r:
        final = midi_partitura.converter(str(origem), str(mxl), staccato=True, prefixo="pm-")
        if "erro" in final:
            return {"arquivo": arquivo, **final}
        nome = id_de(arquivo)
        if (ataques((mxl / f"{arquivo}.musicxml").read_bytes())
                != ataques((mxl / f"{nome}.musicxml").read_bytes())):
            return {"arquivo": arquivo, "erro": "o staccato mudou o ataque de alguma nota"}
        r["staccatos"] = final["staccatos"]
        shutil.copyfile(origem, out / "mid" / f"{arquivo}.mid")
    return {"arquivo": arquivo, **r}


def converter(src: Path, out: Path, processos: int = 4, refazer: bool = False) -> dict:
    (out / "mxl").mkdir(parents=True, exist_ok=True)
    (out / "mid").mkdir(parents=True, exist_ok=True)
    feitas = {}
    for linha in [] if refazer else ler_csv(out / "_resultado.csv"):
        a = linha["arquivo"]
        if (not linha.get("erro") and (out / "mxl" / f"{a}.mxl").is_file()
                and (out / "mxl" / f"{id_de(a)}.mxl").is_file()
                and (out / "mid" / f"{a}.mid").is_file()):
            feitas[a] = linha
    arquivos = [linha["arquivo"] for linha in ler_csv(out / "lista.csv")]
    tarefas = [(a, str(src), out) for a in arquivos if a not in feitas]
    if tarefas:
        with multiprocessing.Pool(processos) as pool:
            for r in pool.imap_unordered(_converter_um, tarefas):
                feitas[r["arquivo"]] = r
    resultados = [feitas[a] for a in arquivos if a in feitas]
    gravar_csv(out / "_resultado.csv", resultados)
    erros = sum(1 for r in resultados if r.get("erro"))
    return {"pecas": len(arquivos), "convertidas": len(resultados) - erros, "erros": erros}


# ---------------------------------------------------------------- admitir

def motivo_de_fora(r: dict, compassos: int | None) -> str:
    """Por que a peça fica de fora da admissão; vazio = entra.
    `r` é o veredito de regua/medir.avaliar_peca; `compassos` vem de regua/medir.analisar_xml."""
    if not r.get("convertida"):
        return "não convertida: " + str(r.get("erro", ""))
    falham = [c for c in CAMPOS_REGUA if not r[c]]
    if r["fidelidade"] < FIDELIDADE_MINIMA:
        falham.append(f"fidelidade {r['fidelidade']}")
    if falham:
        return "reprovada: " + ", ".join(falham)
    if r["fusas"] > LIMITE_FUSAS:
        return f"mais de {LIMITE_FUSAS} fusas ({r['fusas']}): execução humana"
    if compassos is None or compassos < 1:
        return f"sem compassos: {compassos}"
    return ""


def _carregar_regua():
    global _regua
    if _regua is None:
        spec = importlib.util.spec_from_file_location("regua_medir", REGUA)
        modulo = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(modulo)
        _regua = modulo
    return _regua


def _avaliar_um(tarefa):
    arquivo, src, out = tarefa
    regua = _carregar_regua()
    xml = out / "mxl" / f"{arquivo}.mxl"
    r = regua.avaliar_peca((arquivo, Path(src) / f"{arquivo}.mid", xml if xml.is_file() else None))
    compassos = len(regua.analisar_xml(xml)["comprimentos"]) if r["convertida"] else None
    return {"arquivo": arquivo, "veredito": r, "compassos": compassos,
            "motivo": motivo_de_fora(r, compassos)}


def admitir(src: Path, out: Path, processos: int = 4) -> tuple[int, int]:
    lista_ = ler_csv(out / "lista.csv")
    resultado = {linha["arquivo"]: linha for linha in ler_csv(out / "_resultado.csv")}
    _carregar_regua()
    tarefas = [(linha["arquivo"], str(src), out) for linha in lista_]
    with multiprocessing.Pool(processos) as pool:
        vereditos = pool.map(_avaliar_um, tarefas)
    admitidas, linhas = [], []
    for linha_lista, v in zip(lista_, vereditos):
        a, r = v["arquivo"], v["veredito"]
        linha = resultado.get(a, {"arquivo": a})
        linha.update({c: r[c] for c in CAMPOS_REGUA + ("fidelidade", "fusas", "tercinas", "notas_ref")})
        linha.update({"compassos": v["compassos"], "admitida": "não" if v["motivo"] else "sim",
                      "motivo": v["motivo"]})
        linhas.append(linha)
        if not v["motivo"]:
            admitidas.append({
                "id": id_de(a), "arquivo": a, "titulo": linha_lista["titulo"],
                "compositor": linha_lista["compositor"], "compassos": v["compassos"],
                "notas": r["notas_ref"], "licenca": LICENCA, "fonte": FONTE, "url": URL,
                "atribuicao": ATRIBUICAO,
            })
    gravar_csv(out / "_resultado.csv", linhas)
    gravar_csv(out.parent / (out.name + ".csv"), admitidas, COLUNAS_CSV)
    return len(admitidas), len(linhas)


# ---------------------------------------------------------------- xml

def xml(out: Path) -> tuple[int, list[str]]:
    """Descompacta o MXL de cada peça aceita para OUT/musicxml/<id>.musicxml.
    Devolve (gravados, erros). Obra com erro não para o lote."""
    from select_piano import xml_do_mxl  # mesmo leitor de tool/extrai_xml.py

    destino = out / "musicxml"
    destino.mkdir(parents=True, exist_ok=True)
    gravados, erros = 0, []
    for linha in ler_csv(out.parent / (out.name + ".csv")):
        id_ = linha["id"]
        try:
            dados = (out / "mxl" / f"{id_}.mxl").read_bytes()
            (destino / f"{id_}.musicxml").write_bytes(xml_do_mxl(dados))
            gravados += 1
        except (OSError, KeyError, ValueError, zipfile.BadZipFile) as e:
            erros.append(f"{id_}: {type(e).__name__}: {e}")
    return gravados, erros


# ---------------------------------------------------------------- conferir

def ler_faixa(caminho: Path, off: int, tamanho: int) -> bytes:
    """Os bytes [off, off+tamanho) do arquivo: o mesmo que um `Range` do app (D3)."""
    with open(caminho, "rb") as f:
        f.seek(off)
        return f.read(tamanho)


def conferir(out: Path, n_amostra: int = 5, semente: int = 1) -> list[str]:
    """Confere o dados-v4 (passo 11) e imprime a contagem por fonte e licença. Devolve os
    problemas (vazia = OK):
    - o index.sqlite íntegro, e as fatias e o entries.csv presentes;
    - PDMX e Mutopia com as mesmas contagens do dist/index.sqlite (a pasta pai de OUT);
    - as obras piano-midi.de são as aceitas do pianomidi.csv, com MXL e MID no entries.csv;
    - n_amostra dessas obras, sorteadas com a semente, lidas por faixa das fatias: CRC32 do
      índice e conteúdo (MXL é ZIP com META-INF/container.xml; MID começa com MThd)."""
    import sample_fetch  # tool/sample_fetch.py: os testes de conteúdo do passo 05

    erros: list[str] = []
    for nome in ("index.sqlite", "index.sqlite.gz", "entries.csv"):
        if not (out / nome).is_file():
            erros.append(f"falta {nome} em {out}")
    for kind in ("mxl", "mid"):
        if not list(out.glob(f"{kind}-*.zip")):
            erros.append(f"sem fatia {kind}-*.zip em {out}")
    if erros:
        return erros

    con = sqlite3.connect(f"file:{out / 'index.sqlite'}?mode=ro", uri=True)
    try:
        integridade = con.execute("PRAGMA integrity_check").fetchone()[0]
        por_fonte = con.execute(
            "SELECT source, license, COUNT(*) FROM works GROUP BY 1, 2 ORDER BY 1, 2"
        ).fetchall()
        pm = con.execute(
            "SELECT hash, mxl_shard, mxl_off, mxl_len, mxl_crc, mid_shard, mid_off, mid_len, mid_crc "
            "FROM works WHERE source = ? ORDER BY hash", (FONTE,)
        ).fetchall()
    finally:
        con.close()
    if integridade != "ok":
        erros.append(f"PRAGMA integrity_check = {integridade}")
    for fonte, licenca, n in por_fonte:
        print(f"{fonte} | {licenca}: {n}")
    print(f"total: {sum(n for _, _, n in por_fonte)} obras")

    referencia = out.parent / "index.sqlite"
    if not referencia.is_file():
        erros.append(f"sem {referencia} para comparar PDMX e Mutopia")
    else:
        con = sqlite3.connect(f"file:{referencia}?mode=ro", uri=True)
        try:
            antes = con.execute(
                "SELECT source, license, COUNT(*) FROM works WHERE source <> ? "
                "GROUP BY 1, 2 ORDER BY 1, 2", (FONTE,)
            ).fetchall()
        finally:
            con.close()
        fontes = {linha[0] for linha in antes}  # as fontes que entraram depois não contam
        agora = [linha for linha in por_fonte if linha[0] in fontes]
        if antes != agora:
            erros.append(f"PDMX e Mutopia diferem de {referencia}: {antes} x {agora}")

    aceitas = {linha["id"] for linha in ler_csv(out.parent / "pianomidi.csv")}
    ids = {linha[0] for linha in pm}
    if ids != aceitas:
        erros.append(f"piano-midi.de no índice ({len(ids)}) diferem das aceitas do "
                     f"pianomidi.csv ({len(aceitas)})")
    entradas: dict[tuple[str, str], list[dict]] = {}
    for linha in ler_csv(out / "entries.csv"):
        entradas.setdefault((linha["hash"], linha["kind"]), []).append(linha)
    for h in sorted(ids):
        for kind in ("mxl", "mid"):
            n = len(entradas.get((h, kind), []))
            if n != 1:
                erros.append(f"{h}: {n} entradas {kind} no entries.csv, esperado 1")
    print(f"piano-midi.de: {len(ids)} obras (aceitas no pianomidi.csv: {len(aceitas)})")
    # O MXL publicado é o final (`pm-*`, com staccato), byte a byte.
    outros = [h for h, ms, mo, ml, *_ in pm
              if ler_faixa(out / f"mxl-{ms:03d}.zip", mo, ml)
              != (out.parent / "pianomidi" / "mxl" / f"{h}.mxl").read_bytes()]
    if outros:
        erros.append(f"{len(outros)} MXL diferentes do convertido, ex.: {outros[0]}")

    amostra = random.Random(semente).sample(pm, min(n_amostra, len(pm)))
    for h, ms, mo, ml, mc, ds, do, dl, dc in amostra:
        for kind, shard, off, tamanho, crc in (("mxl", ms, mo, ml, mc), ("mid", ds, do, dl, dc)):
            nome = f"{kind}-{shard:03d}.zip"
            corpo = ler_faixa(out / nome, off, tamanho)
            problemas = []
            if len(corpo) != tamanho:
                problemas.append(f"{len(corpo)} bytes na faixa, esperado {tamanho}")
            elif zlib.crc32(corpo) & 0xFFFFFFFF != crc & 0xFFFFFFFF:
                problemas.append("CRC32 diferente do índice")
            ent = entradas.get((h, kind), [])
            if ent and (ent[0]["shard"], int(ent[0]["data_offset"]), int(ent[0]["size"]),
                        int(ent[0]["crc32"])) != (nome, off, tamanho, crc & 0xFFFFFFFF):
                problemas.append("índice e entries.csv divergem")
            problemas += (sample_fetch.conferir_mxl(corpo) if kind == "mxl"
                          else sample_fetch.conferir_midi(corpo))
            erros += [f"{h} {kind}: {p}" for p in problemas]
    print(f"amostra: {len(amostra)} peças piano-midi.de (semente {semente}): "
          "MXL e MID por faixa, CRC32 e conteúdo")
    return erros


# ---------------------------------------------------------------- CLI

def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Lote das peças do piano-midi.de (plano 22, passo 07).")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p_lista = sub.add_parser("lista", help="grava lista.csv")
    p_lista.add_argument("--src", type=Path, default=SRC_PADRAO)
    p_lista.add_argument("--out", type=Path, required=True)
    p_conv = sub.add_parser("converter", help="converte os MIDIs para MXL (retomável)")
    p_conv.add_argument("--src", type=Path, default=SRC_PADRAO)
    p_conv.add_argument("--out", type=Path, required=True)
    p_conv.add_argument("--processos", type=int, default=4)
    p_conv.add_argument("--refazer", action="store_true", help="converte de novo as já feitas")
    p_adm = sub.add_parser("admitir", help="aplica a régua e grava o CSV das aceitas")
    p_adm.add_argument("--src", type=Path, default=SRC_PADRAO)
    p_adm.add_argument("--out", type=Path, required=True)
    p_adm.add_argument("--processos", type=int, default=4)
    p_xml = sub.add_parser("xml", help="descompacta o MXL das aceitas para musicxml/")
    p_xml.add_argument("--out", type=Path, required=True)
    p_conf = sub.add_parser("conferir", help="confere o dados-v4 (índice, fatias e CRC)")
    p_conf.add_argument("--out", type=Path, required=True)
    a = ap.parse_args(argv)

    if a.cmd == "lista":
        print(f"lista: {lista(a.src, a.out)} peças em {a.out / 'lista.csv'}")
    elif a.cmd == "converter":
        r = converter(a.src, a.out, a.processos, a.refazer)
        print(f"converter: {r['convertidas']} de {r['pecas']} convertidas, {r['erros']} com erro")
    elif a.cmd == "xml":
        gravados, erros = xml(a.out)
        print(f"xml: {gravados} XML em {a.out / 'musicxml'}; erros: {len(erros)}")
        for e in erros:
            print("  " + e, file=sys.stderr)
        return 1 if erros else 0
    elif a.cmd == "conferir":
        erros = conferir(a.out)
        for e in erros:
            print("ERRO " + e, file=sys.stderr)
        if erros:
            print(f"conferir: {len(erros)} problema(s)")
            return 1
        print("OK")
    else:
        n, total = admitir(a.src, a.out, a.processos)
        print(f"admitir: {n} de {total} admitidas em {a.out.parent / (a.out.name + '.csv')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
