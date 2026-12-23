#!/usr/bin/env python3
"""Partituras do Instituto Chopin (NIFC), de Humdrum para MusicXML (D21).

Duas coleções, ambas CC BY 4.0, baixadas do Zenodo para ~/dados/nifc:
  chopin/  primeiras edições de Chopin (registro 14879352)
  polish/  Polish Music Heritage in Open Access (registro 7118990)

Uso, a partir da raiz (converter precisa do venv com converter21 e verovio):
  dist/nifc/venv/bin/python tool/nifc.py converter --out dist/nifc [--amostra N]
  python3 tool/nifc.py admitir --out dist/nifc
  python3 tool/nifc.py conferir --out dist/dados-v5

converter  OUT/mxl|mid|musicxml/<id>.* e OUT/_resultado.csv. Retomável.
admitir    grava dist/nifc.csv com uma edição por obra (e `dedup`: 0 = já existe no
           catálogo, 1 = nova, como no PDMX) e completa OUT/_resultado.csv com o motivo
           de quem ficou de fora.
conferir   confere índice, fatias e CRC, e que as outras fontes não mudaram.

A fidelidade compara o MusicXML com o próprio Humdrum, compasso a compasso, com um leitor
de Humdrum escrito aqui, que não usa o do conversor: `alturas` (altura) e `ritmo` (altura,
início no compasso e duração).
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import multiprocessing
import random
import re
import sqlite3
import sys
import unicodedata
import xml.etree.ElementTree as ET
import zipfile
import zlib
from collections import Counter, defaultdict
from difflib import SequenceMatcher
from fractions import Fraction
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

SRC_PADRAO = Path.home() / "dados" / "nifc"
FONTE = "Chopin Institute"
LICENCA = "cc-by-4.0"
COLECOES = {
    "chopin": ("ch", "https://github.com/pl-wnifc/humdrum-chopin-first-editions",
               "First Editions of Fryderyk Chopin's Music. Copyright 2017-2021 The Fryderyk "
               "Chopin Institute (https://nifc.pl), https://chopinscores.org"),
    "polish": ("pl", "https://github.com/pl-wnifc/humdrum-polish-scores",
               "Polish Music Heritage in Open Access. The Fryderyk Chopin Institute "
               "(https://nifc.pl), https://polishscores.org"),
}
ALTURAS_MINIMA = 0.98
RITMO_MINIMO = 0.95
MIN_COMPASSOS = 4
MIN_NOTAS_PAUTA2 = 8
# Sem fórmula de compasso; com a que o medidor põe, derruba o Verovio (e derrubaria o app).
FORA = {"nifc-pl-pl-sa--552-a-ix-32--015_anonim--keyboard-piece"}
# Com orquestra, trio ou dois pianos: o arquivo traz só a parte do piano.
OPUS_FORA = {2, 3, 8, 11, 13, 14, 21, 73}
# Nestes opus, o fim do nome do arquivo é o número da peça (nos outros, pode ser o movimento).
OPUS_NUMERADOS = {10, 25, 28, 48, 50, 64}
COLUNAS_CSV = ["id", "titulo", "compositor", "compassos", "notas", "alturas", "ritmo",
               "dedup", "repete", "licenca", "fonte", "url", "atribuicao"]


# ---------------------------------------------------------------- Humdrum

def registro(texto: str, chave: str) -> str:
    """O valor de `!!!CHAVE:` (ou `!!!CHAVE@XX:`); vazio se não há."""
    m = re.search(rf"^!!!{re.escape(chave)}(?:@+\w+)?:[ \t]*(.*)$", texto, re.M)
    return m[1].strip() if m else ""


def _troca_sic(tok: str, layout: str) -> str:
    """Aplica `!LO:SIC:...:s=X` (o texto corrigido pelos editores) a um token."""
    m = re.search(r"(?:^|:)s=([^:]+)", layout)
    if not m or not re.match(r"[\[({&<]*\d", m[1]):
        return tok
    partes = tok.split(" ")
    n = re.search(r"(?:^|:)n=(\d+)", layout)
    if n is None:
        velho, novo = tok, m[1]
    else:
        i = int(n[1]) - 1
        if not 0 <= i < len(partes):
            return tok
        velho, novo = partes[i], m[1]
    if not re.search(r"[LJKk]", novo):  # a correção costuma omitir as barras de ligação
        novo += "".join(re.findall(r"[LJKk]", velho))
    if n is None:
        return novo
    partes[i] = novo
    return " ".join(partes)


def _interpretacao(campo: str) -> str:
    """As duas pautas são um piano só (a coleção polonesa as marca como duas partes), e o
    trêmolo sai por extenso, como está no arquivo, em vez de abreviado. Os rótulos de
    seção (`*>A`) saem: as repetições já estão nas barras."""
    if re.fullmatch(r"\*part\d+", campo):
        return "*part1"
    if re.fullmatch(r"\*(group\d+|I[GC]\w+|X?tremolo|X?rep|>.*)", campo):
        return "*"
    return campo


def limpar_kern(texto: str) -> str:
    """Aplica as correções editoriais e tira os comentários dos revisores (`t=P:`,
    `problem`), que sairiam impressos na partitura."""
    saida: list[str] = []
    sic: dict[int, str] = {}
    for linha in texto.lstrip("\ufeff").splitlines():
        if not linha.strip():
            continue
        campos = linha.split("\t")
        if linha.startswith("!!"):
            if linha.startswith("!!!system-decoration"):
                continue
            if not re.match(r"!!LO:TX.*(t=P:|problem)", linha):
                saida.append(linha.replace('"italics"', '"italic"'))
        elif linha.startswith("!"):
            for i, c in enumerate(campos):
                if c.startswith("!LO:SIC"):
                    sic[i] = c[len("!LO:SIC"):]
                    campos[i] = "!"
                elif c.startswith("!LO:") and re.search(r"t=P:|problem|^!LO:N:.*vis=", c):
                    campos[i] = "!"
            if any(c != "!" for c in campos):
                saida.append("\t".join(campos))
        else:
            if linha[0] not in "*=":
                campos = [_troca_sic(c, sic[i]) if i in sic and c != "." else c
                          for i, c in enumerate(campos)]
                sic = {}
            elif linha[0] == "*" and linha[1] != "*":
                campos = list(map(_interpretacao, campos))
                if all(c == "*" for c in campos):
                    continue
            saida.append("\t".join(campos))
    # sem a chave das duas pautas, o conversor pode fazer duas partes
    saida.append("!!!system-decoration: {(s1,s2)}")
    return "\n".join(saida) + "\n"


_SEMI = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}


def _altura(sub: str) -> int | None:
    # o acento pode vir no meio da nota: `12f^>-X`
    m = re.search(r"([a-g]+|[A-G]+)([#-]*)", re.sub(r"[\^>'~`]", "", sub))
    if not m:
        return None
    letras = m[1]
    oitava = 3 + len(letras) if letras[0].islower() else 4 - len(letras)
    return (12 * (oitava + 1) + _SEMI[letras[0].lower()]
            + m[2].count("#") - m[2].count("-"))


def _duracao(tok: str) -> Fraction | None:
    """Duração em semínimas; apojatura é 0; sem número, None."""
    if "q" in tok or "Q" in tok:
        return Fraction(0)
    m = re.search(r"(\d+)(?:%(\d+))?(\.*)", tok)
    if not m:
        return None
    n = int(m[1])
    base = Fraction(8 * 2 ** (len(m[1]) - 1) if n == 0 else Fraction(4, n))
    base *= int(m[2] or 1)
    return base * (2 - Fraction(1, 2 ** len(m[3])))


def notas_do_kern(texto: str) -> list[list[tuple]]:
    """[(início, altura, duração, pauta), ...] por compasso com notas. Pauta 1 = a de cima
    (a última coluna **kern)."""
    linhas = [l.split("\t") for l in texto.splitlines() if l and not l.startswith("!")]
    ex = next(l for l in linhas if l[0].startswith("**"))
    kern = [i for i, c in enumerate(ex) if c == "**kern"]
    colunas = [{"p": len(kern) - kern.index(i) if i in kern else 0, "fim": Fraction(0)}
               for i in range(len(ex))]
    compassos: list[list[tuple]] = []
    atual: list[tuple] = []
    inicio = Fraction(0)
    for campos in linhas[linhas.index(ex) + 1:]:
        if campos[0].startswith("="):
            fim = max((c["fim"] for c in colunas), default=inicio)
            if atual:
                compassos.append(atual)
            atual, inicio = [], fim
            for c in colunas:
                c["fim"] = fim
        elif campos[0].startswith("*"):
            novas, i = [], 0
            while i < len(campos):
                if campos[i] == "*^":
                    novas += [dict(colunas[i]), dict(colunas[i])]
                elif campos[i] == "*v":
                    j = i
                    while j + 1 < len(campos) and campos[j + 1] == "*v" and \
                            colunas[j + 1]["p"] == colunas[i]["p"]:
                        j += 1
                    novas.append({"p": colunas[i]["p"],
                                  "fim": max(c["fim"] for c in colunas[i:j + 1])})
                    i = j
                elif campos[i] == "*x" and i + 1 < len(campos):
                    novas += [colunas[i + 1], colunas[i]]
                    i += 1
                elif campos[i] != "*-":
                    novas.append(colunas[i])
                i += 1
            colunas = novas
        else:
            ativos = [(c, colunas[i]) for i, c in enumerate(campos)
                      if i < len(colunas) and colunas[i]["p"] and c != "."]
            reais = [(c, col) for c, col in ativos if _duracao(c)]
            if not reais:
                agora = max((col["fim"] for _, col in ativos), default=inicio)
            else:
                agora = max(col["fim"] for _, col in reais)
            for tok, col in ativos:
                d = _duracao(tok)
                if d is None:
                    continue
                if "r" not in tok:
                    for sub in tok.split(" "):
                        a = _altura(sub)
                        if a is not None:
                            atual.append((agora - inicio, a, d, col["p"]))
                if d:
                    col["fim"] = agora + d
    if atual:
        compassos.append(atual)
    return compassos


# ---------------------------------------------------------------- MusicXML

_PASSO = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def notas_do_xml(xml: bytes) -> list[list[tuple]]:
    """O mesmo formato de `notas_do_kern`, lido da primeira parte do MusicXML."""
    parte = ET.fromstring(xml).find("part")
    compassos, div = [], 1
    for medida in parte.findall("measure"):
        t = ultimo = Fraction(0)
        notas = []
        for e in medida:
            if e.tag == "attributes":
                div = int(e.findtext("divisions") or div)
            elif e.tag in ("backup", "forward"):
                d = Fraction(e.findtext("duration")) / div
                t += d if e.tag == "forward" else -d
            elif e.tag == "note":
                graca = e.find("grace") is not None
                d = Fraction(0) if graca else Fraction(e.findtext("duration") or 0) / div
                acorde = e.find("chord") is not None
                ini = ultimo if acorde else t
                p = e.find("pitch")
                if p is not None:
                    a = (12 * (int(p.findtext("octave")) + 1) + _PASSO[p.findtext("step")]
                         + int(float(p.findtext("alter") or 0)))
                    notas.append((ini, a, d, int(e.findtext("staff") or 1)))
                if not acorde:
                    ultimo = t
                    t += d
        if notas:
            compassos.append(notas)
    return compassos


# Figuras de metrônomo do SMuFL (metNote*), que saem como quadradinho no texto.
_FIGURAS = {"\ue1d2": "whole", "\ue1d3": "half", "\ue1d4": "half", "\ue1d5": "quarter",
            "\ue1d6": "quarter", "\ue1d7": "eighth", "\ue1d8": "eighth", "\ue1d9": "16th",
            "\ueca2": "whole", "\ueca3": "half", "\ueca4": "half", "\ueca5": "quarter",
            "\ueca6": "quarter", "\ueca7": "eighth", "\ueca8": "eighth", "\ueca9": "16th"}
_METRONOMO = re.compile(r"[\[(]?\s*([" + "".join(_FIGURAS) + r"])\s*([.\ue1e7\uecb7]?)\s*=\s*"
                        r"(\d+)\s*[.\])]*")


def _arrumar_texto(direcao: ET.Element) -> None:
    """Andamento acima da pauta, sem o itálico que o Verovio põe por conta própria, e o
    metrônomo como símbolo, não como letra de uma fonte que o celular não tem."""
    for tipo in list(direcao.findall("direction-type")):
        for w in tipo.findall("words"):
            w.attrib.setdefault("font-style", "normal")
            if w.get("font-weight") == "bold" and direcao.get("placement") is None:
                direcao.set("placement", "above")
            m = _METRONOMO.search(w.text or "")
            if m is None:
                continue
            w.text = re.sub(r"\s+", " ", w.text[:m.start()] + w.text[m.end():]).strip()
            novo = ET.Element("direction-type")
            met = ET.SubElement(novo, "metronome")
            ET.SubElement(met, "beat-unit").text = _FIGURAS[m[1]]
            if m[2]:
                ET.SubElement(met, "beat-unit-dot")
            ET.SubElement(met, "per-minute").text = m[3]
            i = list(direcao).index(tipo)
            direcao.insert(i + 1, novo)
            if not w.text and len(tipo) == 1:
                direcao.remove(tipo)


def _haste(nota: ET.Element, sentido: str) -> None:
    if nota.find("stem") is not None or nota.find("grace") is not None or \
            nota.find("rest") is not None or nota.findtext("type") in ("whole", "breve"):
        return
    haste = ET.Element("stem")
    haste.text = sentido
    antes = ("type", "dot", "accidental", "time-modification")
    pos = max((i for i, e in enumerate(nota) if e.tag in antes), default=None)
    if pos is not None:
        nota.insert(pos + 1, haste)


def arrumar_xml(xml: bytes) -> bytes:
    """Defeitos de leitura que a conferência das notas não vê: textos (acima) e hastes.
    Notas ligadas por barra seguem a haste escrita numa delas; sem nenhuma, em compasso
    com mais de uma voz na pauta, a primeira voz vai para cima e as outras para baixo."""
    raiz = ET.fromstring(xml)
    for d in raiz.iter("direction"):
        _arrumar_texto(d)
    for medida in raiz.iter("measure"):
        vozes: dict[tuple[str, str], list[ET.Element]] = defaultdict(list)
        for n in medida.findall("note"):
            vozes[(n.findtext("staff") or "1", n.findtext("voice") or "1")].append(n)
        for (pauta, voz), notas in vozes.items():
            irmas = [int(v) for (p, v), ns in vozes.items()
                     if p == pauta and any(n.find("pitch") is not None for n in ns)]
            padrao = None
            if len(irmas) > 1:
                padrao = "up" if int(voz) == min(irmas) else "down"
            grupo: list[ET.Element] = []
            for n in notas:
                if n.find("chord") is None and n.find("grace") is None:
                    inicio = n.findtext("beam[@number='1']")
                    if inicio in (None, "begin") and grupo:
                        _hastes_do_grupo(grupo, padrao)
                        grupo = []
                if n.find("grace") is None:
                    grupo.append(n)
            _hastes_do_grupo(grupo, padrao)
    return ET.tostring(raiz, encoding="UTF-8", xml_declaration=True)


def _hastes_do_grupo(grupo: list[ET.Element], padrao: str | None) -> None:
    escritas = {n.findtext("stem") for n in grupo} & {"up", "down"}
    if len(escritas) == 1:
        sentido = escritas.pop()
    elif not escritas and padrao:
        sentido = padrao
    else:
        return  # grupo com hastes dos dois lados é de propósito
    for n in grupo:
        _haste(n, sentido)


# ---------------------------------------------------------------- comparação

def _f1(a: list[list[tuple]], b: list[list[tuple]], chave) -> float:
    comum = sum(sum((Counter(map(chave, x)) & Counter(map(chave, y))).values())
                for x, y in zip(a, b))
    total = sum(map(len, a)) + sum(map(len, b))
    return round(2 * comum / total, 4) if total else 0.0


def fidelidade(ref: list[list[tuple]], obtido: list[list[tuple]]) -> tuple[float, float]:
    """(alturas, ritmo), de 0 a 1, com tempos a 1/48 de semínima. Se o número de compassos difere, alinha pelos iguais."""
    if len(ref) != len(obtido):
        ch = [[tuple(sorted(n[1] for n in c)) for c in m] for m in (ref, obtido)]
        pares: list[tuple] = []
        for op, i1, i2, j1, j2 in SequenceMatcher(None, *ch, autojunk=False).get_opcodes():
            for k in range(max(i2 - i1, j2 - j1)):
                pares.append((ref[i1 + k] if i1 + k < i2 else [],
                              obtido[j1 + k] if j1 + k < j2 else []))
        ref, obtido = [p[0] for p in pares], [p[1] for p in pares]
    return _f1(ref, obtido, lambda n: n[1]), _f1(ref, obtido, lambda n: (
        round(float(n[0]) * 48), n[1], round(float(n[2]) * 48)))


TAM_TRECHO = 8


def trechos(compassos: list[list[tuple]]) -> set[int]:
    """Impressão digital da obra: os trechos de 8 notas seguidas da voz de cima."""
    linha = []
    for c in compassos:
        topo: dict[Fraction, int] = {}
        for ini, a, d, pauta in c:
            if d and pauta == 1:
                topo[ini] = max(a, topo.get(ini, 0))
        linha += [topo[k] for k in sorted(topo)]
    saida = set()
    for i in range(len(linha) - TAM_TRECHO + 1):
        t = linha[i:i + TAM_TRECHO]
        passos = [b - a for a, b in zip(t, t[1:])]
        if all(0 <= p <= 2 for p in passos) or all(-2 <= p <= 0 for p in passos):
            continue  # escala: está em qualquer obra
        saida.add(zlib.crc32(bytes(x % 128 for x in t)))
    return saida


def semelhanca(a: set[int], b: set[int]) -> float:
    """Fração da menor obra que está na outra (0 a 1); obra curta demais dá 0."""
    menor = min(len(a), len(b))
    return len(a & b) / menor if menor >= 12 else 0.0


# ---------------------------------------------------------------- seleção e nomes

def motivo_da_selecao(colecao: str, nome: str, texto: str) -> str:
    """Vazio se o arquivo é para piano solo; senão o motivo."""
    ex = re.search(r"^\*\*.*$", texto, re.M)
    if ex is None or ex[0].split("\t").count("**kern") != 2:
        return "não tem duas pautas"
    if "**text" in ex[0]:
        return "tem letra"
    if colecao == "chopin":
        opus = re.match(r"0*(\d+)", nome)
        if opus and int(opus[1]) in OPUS_FORA:
            return "parte de piano de obra com outros instrumentos"
        if re.search(r"piano|primo|secondo|violon|cello", nome, re.I):
            return "parte de piano de obra com outros instrumentos"
        if re.search(r"Trio|Concerto", registro(texto, "AGN")):
            return "parte de piano de obra com outros instrumentos"
        return ""
    instrumentos = set(re.findall(r"\*I([a-z]\w*)", texto))
    if not instrumentos & {"piano", "forte", "cemba", "cklav"} or "organ" in instrumentos:
        return "não é para piano"
    return ""


def id_de(colecao: str, nome: str) -> str:
    plano = unicodedata.normalize("NFKD", nome).encode("ascii", "ignore").decode()
    return f"nifc-{COLECOES[colecao][0]}-" + re.sub(r"[^A-Za-z0-9_-]+", "-", plano)


def _tom(texto: str) -> str:
    m = re.search(r"^\*(?:[^\t]*\t)*?\*?([A-Ga-g])([#-]?):", texto, re.M)
    if not m:
        return ""
    alt = {"#": "-sharp", "-": "-flat", "": ""}[m[2]]
    return f"{m[1].upper()}{alt} {'major' if m[1].isupper() else 'minor'}"


def titulo_chopin(nome: str, texto: str) -> tuple[str, bool]:
    """(título, se veio do catálogo RISM): 'Mazurka in E minor, Op. 17, No. 2'."""
    opus = re.match(r"0*(\d+)", nome)
    rism = re.sub(r"\s+", " ", registro(texto, "rism-title"))
    m = re.match(r"(?!\d)(.+? in [A-G](?:-\w+)? (?:major|minor))\b(.*)", rism, re.I)
    no = re.search(r"-(\d{3})$", nome)
    do_arquivo = int(no[1]) if no and opus and int(opus[1]) in OPUS_NUMERADOS else None
    no = re.search(r"no\.?\s*(\d+)", m[2], re.I) if m else None
    numero = int(no[1]) if no else None
    if numero and do_arquivo and numero != do_arquivo:
        m = None  # o rótulo do RISM é de outra peça (ex.: o do Op. 10 No. 12 no No. 11)
    if m:
        base = m[1]
    else:
        tom = _tom(texto)
        forma = registro(texto, "AGN").split(";")[0].strip() or "Piano piece"
        base = f"{forma} in {tom}" if tom else forma
        no = re.search(r"(?:No\.?|N\.)\s*(\d+)", registro(texto, "OTL"))
        numero = int(no[1]) if no else None
    numero = numero or do_arquivo
    base = re.sub(r" in ([a-g])\b", lambda x: f" in {x[1].upper()}", base)
    titulo = base[0].upper() + base[1:]
    if opus:
        titulo += f", Op. {int(opus[1])}"
        if numero and not base.startswith("Sonata"):
            titulo += f", No. {numero}"
    if base.startswith("Sonata"):
        mov = re.search(r"-(\d{3})$", nome)
        if mov:
            titulo += f" ({['I', 'II', 'III', 'IV', 'V'][int(mov[1]) - 1]})"
    return titulo, bool(m)


def nome_direto(com: str) -> str:
    """'Szymanowska, Maria' -> 'Maria Szymanowska'; 'Anonim' -> 'Anonymous'."""
    if com in ("", "Anonim"):
        return "Anonymous"
    return " ".join(reversed([p.strip() for p in com.split(",", 1)]))


def titulo_polones(texto: str) -> str:
    otl = re.sub(r"\s*\|\s*", " ", registro(texto, "OTL")).strip(" .")
    gtl = re.sub(r"\s*\|\s*", " ", registro(texto, "GTL")).strip(" .")
    if gtl and gtl.lower() not in otl.lower():
        return f"{gtl}: {otl}" if otl else gtl
    return otl or "Piano piece"


def _opus_e_numero(titulo: str) -> str:
    """Vazio nos opus em que as edições numeram as peças de outro jeito (ex.: Op. 41)."""
    m = re.search(r"Op\. (\d+), No\. \d+$", titulo)
    return m[0] if m and int(m[1]) in OPUS_NUMERADOS else ""


def corrigir_rotulos(linhas: list[dict]) -> None:
    """Sem rótulo próprio do RISM, a peça usa o de outra edição do mesmo opus e número."""
    chopin = [l for l in linhas if l["colecao"] == "chopin" and _opus_e_numero(l["titulo"])]
    do_rism = {_opus_e_numero(l["titulo"]): l["titulo"] for l in chopin if int(l["rism"])}
    for l in chopin:
        if not int(l["rism"]):
            l["titulo"] = do_rism.get(_opus_e_numero(l["titulo"]), l["titulo"])


def listar(src: Path) -> list[dict]:
    """Todos os .krn, com o motivo de ficar fora (vazio = candidato)."""
    linhas = []
    for colecao in COLECOES:
        raiz = src / colecao
        for f in sorted(raiz.rglob("*.krn")):
            texto = f.read_text("utf-8", "replace")
            rel = f.relative_to(raiz)
            versao = rel.parts[0].rsplit("-", 1)[-1]
            url = f"{COLECOES[colecao][1]}/blob/{versao}/{'/'.join(rel.parts[1:])}"
            if colecao == "chopin":
                titulo, rism = titulo_chopin(f.stem, texto)
                compositor = "Frédéric Chopin"
            else:
                titulo, rism = titulo_polones(texto), False
                compositor = nome_direto(registro(texto, "COM"))
            linhas.append({
                "id": id_de(colecao, f.stem), "colecao": colecao, "arquivo": str(f),
                "titulo": titulo, "rism": int(rism), "compositor": compositor, "url": url,
                "acervo": f"{registro(texto, 'SMS-siglum')} {registro(texto, 'SMS-shelfmark')}"
                          f" {registro(texto, 'SMS-shelfwork').split(' ')[0]}".strip(),
                "motivo": motivo_da_selecao(colecao, f.stem, texto),
            })
    corrigir_rotulos(linhas)
    return linhas


# ---------------------------------------------------------------- CSV

def ler_csv(caminho: Path) -> list[dict]:
    with open(caminho, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def gravar_csv(caminho: Path, linhas: list[dict], colunas: list[str]) -> None:
    with open(caminho, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, colunas, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(linhas)


# ---------------------------------------------------------------- converter

def gravar_mxl(caminho: Path, xml: bytes) -> None:
    """MXL com datas fixas: o mesmo XML gera os mesmos bytes."""
    container = (b'<?xml version="1.0" encoding="UTF-8"?>\n<container><rootfiles><rootfile '
                 b'full-path="score.musicxml" media-type="application/vnd.recordare.musicxml'
                 b'+xml"/></rootfiles></container>\n')
    with zipfile.ZipFile(caminho, "w", zipfile.ZIP_DEFLATED) as z:
        for nome, dados in (("META-INF/container.xml", container), ("score.musicxml", xml)):
            z.writestr(zipfile.ZipInfo(nome, (1980, 1, 1, 0, 0, 0)), dados,
                       zipfile.ZIP_DEFLATED)


def _converter_um(tarefa: tuple[dict, str]) -> dict:
    import base64
    import contextlib
    import warnings
    warnings.filterwarnings("ignore")
    import converter21
    import music21
    import verovio

    linha, out = tarefa[0], Path(tarefa[1])
    r = {k: linha[k] for k in ("id", "colecao", "titulo", "rism", "compositor", "url",
                               "acervo")}
    try:
        kern = limpar_kern(Path(linha["arquivo"]).read_text("utf-8", "replace"))
        ref = notas_do_kern(kern)
        converter21.register()
        with contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()):
            s = music21.converter.parseData(kern, format="humdrum")
            md = music21.metadata.Metadata()
            md.title, md.composer = linha["titulo"], linha["compositor"]
            md.copyright = COLECOES[linha["colecao"]][2] + ". CC BY 4.0"
            for velho in list(s.getElementsByClass(music21.metadata.Metadata)):
                s.remove(velho)
            s.insert(0, md)
            destino = out / "musicxml" / f"{linha['id']}.musicxml"
            s.write("musicxml", str(destino), makeNotation=False)
        xml = arrumar_xml(destino.read_bytes())
        destino.write_bytes(xml)
        obtido = notas_do_xml(xml)
        partes = len(ET.fromstring(xml).findall("part"))
        alturas, ritmo = fidelidade(ref, obtido)
        verovio.enableLog(verovio.LOG_OFF)
        tk = verovio.toolkit()
        tk.setOptions({"inputFrom": "xml"})
        if not tk.loadData(xml.decode("utf-8")):
            raise ValueError("o Verovio não abriu o MusicXML")
        (out / "mid" / f"{linha['id']}.mid").write_bytes(base64.b64decode(tk.renderToMIDI()))
        gravar_mxl(out / "mxl" / f"{linha['id']}.mxl", xml)
        r |= {"partes": partes, "compassos": len(obtido), "notas": sum(map(len, ref)),
              "notas_pauta2": sum(1 for c in ref for n in c if n[3] == 2),
              "alturas": alturas, "ritmo": ritmo,
              "erro": ""}
    except Exception as e:  # noqa: BLE001  uma peça ruim não para o lote
        r["erro"] = f"{type(e).__name__}: {str(e)[:160]}"
    return r


COLUNAS_RESULTADO = ["id", "colecao", "titulo", "rism", "compositor", "url", "acervo",
                     "partes", "compassos", "notas", "notas_pauta2", "alturas", "ritmo",
                     "erro", "motivo"]


def converter(src: Path, out: Path, processos: int, amostra: int = 0) -> list[dict]:
    for sub in ("mxl", "mid", "musicxml"):
        (out / sub).mkdir(parents=True, exist_ok=True)
    destino = out / ("_amostra.csv" if amostra else "_resultado.csv")
    todos = listar(src)
    print("arquivos:", len(todos), dict(Counter(l["motivo"] or "candidato" for l in todos)))
    candidatos = [l for l in todos if not l["motivo"]]
    feitos = {}
    if amostra:
        candidatos = random.Random(1).sample(candidatos, amostra)
    elif destino.is_file():
        feitos = {r["id"]: r for r in ler_csv(destino)
                  if not r["erro"] and (out / "mxl" / f"{r['id']}.mxl").is_file()}
    tarefas = [(l, str(out)) for l in candidatos if l["id"] not in feitos]
    with multiprocessing.Pool(processos, maxtasksperchild=40) as pool:
        for i, r in enumerate(pool.imap_unordered(_converter_um, tarefas), 1):
            feitos[r["id"]] = r
            if i % 50 == 0:
                print(f"  {i}/{len(tarefas)}", flush=True)
                gravar_csv(destino, list(feitos.values()), COLUNAS_RESULTADO)
    linhas = [feitos[l["id"]] for l in candidatos]
    gravar_csv(destino, linhas, COLUNAS_RESULTADO)
    return linhas


# ---------------------------------------------------------------- admitir

def motivo_de_fora(r: dict) -> str:
    if r["id"] in FORA:
        return "derruba o Verovio"
    if r["erro"]:
        return "não convertida: " + r["erro"]
    if int(r["partes"]) != 1:
        return f"{r['partes']} partes"
    if int(r["compassos"]) < MIN_COMPASSOS:
        return f"menos de {MIN_COMPASSOS} compassos"
    if int(r["notas_pauta2"]) < MIN_NOTAS_PAUTA2:
        return "poucas notas na pauta 2"
    if float(r["alturas"]) < ALTURAS_MINIMA or float(r["ritmo"]) < RITMO_MINIMO:
        return f"fidelidade: alturas {r['alturas']}, ritmo {r['ritmo']}"
    return ""


def agrupar_edicoes(linhas: list[dict], minimo: float = 0.5) -> list[list[dict]]:
    """Junta as edições da mesma obra (mesma coleção e compositor) pelo conteúdo. Exige
    tamanho parecido, para não juntar um tema com as variações dele."""
    grupos: list[list[dict]] = []
    for r in linhas:
        for g in grupos:
            a, b = g[0], r
            if (a["colecao"], a["compositor"]) != (b["colecao"], b["compositor"]):
                continue
            obra = _opus_e_numero(a.get("titulo", ""))
            if obra and obra == _opus_e_numero(b.get("titulo", "")):
                g.append(r)
                break
            na, nb = int(a["notas"]), int(b["notas"])
            if min(na, nb) / max(na, nb) >= 0.6 and semelhanca(a["_t"], b["_t"]) >= minimo:
                g.append(r)
                break
        else:
            grupos.append([r])
    return grupos


def _trechos_do_arquivo(caminho: Path) -> set[int]:
    return trechos(notas_do_xml(caminho.read_bytes()))


def _trechos_do_catalogo(tarefa: tuple[str, str, int, int]) -> tuple[str, set[int]]:
    from select_piano import xml_do_mxl

    h, fatia, off, tamanho = tarefa
    try:
        with open(fatia, "rb") as f:
            f.seek(off)
            return h, trechos(notas_do_xml(xml_do_mxl(f.read(tamanho))))
    except Exception:  # noqa: BLE001  obra que não se lê não é comparada
        return h, set()


def ja_no_catalogo(novas: list[dict], base: Path, processos: int,
                   minimo: float = 0.5) -> dict[str, tuple[str, float]]:
    """{id: (título da obra do catálogo, semelhança)} das que já existem em `base`
    (pasta com index.sqlite e fatias das outras fontes)."""
    con = sqlite3.connect(f"file:{base / 'index.sqlite'}?mode=ro", uri=True)
    obras = con.execute("SELECT hash, mxl_shard, mxl_off, mxl_len, composer || ': ' || song "
                        "FROM works WHERE mxl_shard IS NOT NULL AND source <> ?",
                        (FONTE,)).fetchall()
    con.close()
    nomes = {o[0]: o[4] for o in obras}
    onde: dict[int, list[int]] = defaultdict(list)
    for i, r in enumerate(novas):
        for t in r["_t"]:
            onde[t].append(i)
    achadas: dict[str, tuple[str, float]] = {}
    with multiprocessing.Pool(processos) as pool:
        for h, ts in pool.imap_unordered(
                _trechos_do_catalogo,
                [(o[0], str(base / f"mxl-{o[1]:03d}.zip"), o[2], o[3]) for o in obras], 50):
            for i in {i for t in ts for i in onde.get(t, ())}:
                # quanto da obra nova está na do catálogo (que pode ser a coleção inteira)
                n = len(novas[i]["_t"])
                s = len(novas[i]["_t"] & ts) / n if n >= 12 else 0.0
                if s >= minimo and s > achadas.get(novas[i]["id"], ("", 0))[1]:
                    achadas[novas[i]["id"]] = (nomes[h], s)
    return achadas


def desempatar_titulos(linhas: list[dict]) -> None:
    """Títulos iguais do mesmo compositor ganham a cota do acervo (ou o número)."""
    n = Counter((l["compositor"], l["titulo"]) for l in linhas)
    for l in linhas:
        if n[(l["compositor"], l["titulo"])] > 1:
            l["titulo"] += f" ({l['acervo'] or l['id'].removeprefix('nifc-ch-')})"


def admitir(out: Path, base: Path, processos: int) -> list[dict]:
    linhas = ler_csv(out / "_resultado.csv")
    atuais = {l["id"]: l for l in listar(SRC_PADRAO)} if SRC_PADRAO.is_dir() else {}
    medidas = out.parent / "nifc-medidas.jsonl"
    sem_nivel = set()
    if medidas.is_file():  # entre edições iguais, prefere a que o medidor de nível lê
        registros = map(json.loads, medidas.read_text("utf-8").splitlines())
        sem_nivel = {m["hash"] for m in registros if not m["ok"]}
    boas = []
    for r in linhas:
        if r["id"] in atuais:  # títulos podem mudar sem converter de novo
            r |= {k: str(atuais[r["id"]][k]) for k in ("titulo", "rism")}
        r["motivo"] = motivo_de_fora(r)
        if not r["motivo"]:
            boas.append(r)
    with multiprocessing.Pool(processos) as pool:
        arquivos = [out / "musicxml" / f"{r['id']}.musicxml" for r in boas]
        for r, t in zip(boas, pool.imap(_trechos_do_arquivo, arquivos, 10)):
            r["_t"] = t
    escolhidas = []
    for g in agrupar_edicoes(boas):
        melhor = max(g, key=lambda r: (r["id"] not in sem_nivel, float(r["ritmo"]) + float(r["alturas"]),
                                       int(r["rism"]), r["id"]))
        for r in g:
            if r is not melhor:
                r["motivo"] = f"outra edição de {melhor['id']}"
        if melhor["colecao"] == "chopin":  # o título mais completo do grupo
            melhor["titulo"] = max([melhor, *g], key=lambda r: (
                r["rism"] == "1", "No." in r["titulo"], " in " in r["titulo"]))["titulo"]
        escolhidas.append(melhor)
    achadas = ja_no_catalogo(escolhidas, base, processos)
    desempatar_titulos(escolhidas)
    for r in escolhidas:
        nome, s = achadas.get(r["id"], ("", 0))
        r |= {"dedup": 0 if nome else 1, "repete": f"{nome} ({s:.2f})" if nome else "",
              "licenca": LICENCA, "fonte": FONTE,
              "atribuicao": f"{COLECOES[r['colecao']][2]}. CC BY 4.0. Source: {r['url']}. "
                            "Converted from Humdrum to MusicXML."}
    escolhidas.sort(key=lambda r: r["id"])
    gravar_csv(out.parent / "nifc.csv", escolhidas, COLUNAS_CSV)
    gravar_csv(out / "_resultado.csv", linhas, COLUNAS_RESULTADO)
    return escolhidas


# ---------------------------------------------------------------- conferir

def conferir(out: Path, base: Path, n_amostra: int = 20) -> list[str]:
    """Problemas do índice em `out` (vazia = OK); `base` é o índice anterior."""
    import sample_fetch
    erros = []

    def ler(caminho: Path, sql: str, *args):
        con = sqlite3.connect(f"file:{caminho}?mode=ro", uri=True)
        try:
            return con.execute(sql, args).fetchall()
        finally:
            con.close()

    indice = out / "index.sqlite"
    if ler(indice, "PRAGMA integrity_check") != [("ok",)]:
        erros.append("integrity_check falhou")
    antes_sql = ("SELECT hash, song, composer, level, license, mxl_crc, mid_crc FROM works "
                 "WHERE source <> ? ORDER BY hash")
    antes, agora = ler(base / "index.sqlite", antes_sql, FONTE), ler(indice, antes_sql, FONTE)
    if antes != agora:
        dif = sum(1 for a, b in zip(antes, agora) if a != b)
        erros.append(f"as outras fontes mudaram: {len(antes)} x {len(agora)} obras, {dif} linhas")
    aceitas = {l["id"] for l in ler_csv(out.parent / "nifc.csv")}
    obras = ler(indice, "SELECT hash, level, attribution, mxl_shard, mxl_off, mxl_len, mxl_crc, "
                "mid_shard, mid_off, mid_len, mid_crc FROM works WHERE source = ?", FONTE)
    if {o[0] for o in obras} != aceitas:
        erros.append(f"{len(obras)} obras no índice, {len(aceitas)} no nifc.csv")
    niveis = map(json.loads, (out.parent / "nifc-niveis.jsonl").read_text("utf-8").splitlines())
    sem_medida = {n["hash"] for n in niveis if not n["ok"]}  # o medidor não leu: fica sem nível
    erros += [f"{o[0]}: sem crédito" for o in obras if not o[2]]
    erros += [f"{o[0]}: sem nível" for o in obras if not o[1] and o[0] not in sem_medida]
    print(f"sem nível: {sum(1 for o in obras if not o[1])} de {len(obras)}")
    for o in random.Random(1).sample(obras, min(n_amostra, len(obras))):
        for kind, (sh, off, tam, crc) in (("mxl", o[3:7]), ("mid", o[7:11])):
            with open(out / f"{kind}-{sh:03d}.zip", "rb") as f:
                f.seek(off)
                corpo = f.read(tam)
            if zlib.crc32(corpo) != crc:
                erros.append(f"{o[0]} {kind}: CRC32 diferente")
            teste = sample_fetch.conferir_mxl if kind == "mxl" else sample_fetch.conferir_midi
            erros += [f"{o[0]} {kind}: {p}" for p in teste(corpo)]
    for linha in ler(indice, "SELECT source, license, COUNT(*) FROM works GROUP BY 1, 2"):
        print(" | ".join(map(str, linha)))
    return erros


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=("converter", "admitir", "conferir"))
    ap.add_argument("--src", type=Path, default=SRC_PADRAO)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--base", type=Path, default=Path("dist/dados-v4"),
                    help="índice e fatias sem esta fonte (padrão: dist/dados-v4)")
    ap.add_argument("--processos", type=int, default=4)
    ap.add_argument("--amostra", type=int, default=0)
    a = ap.parse_args(argv)
    if a.cmd == "converter":
        r = converter(a.src, a.out, a.processos, a.amostra)
        print(f"converter: {len(r)} peças, {sum(1 for x in r if x['erro'])} com erro")
    elif a.cmd == "admitir":
        r = admitir(a.out, a.base, a.processos)
        print(f"admitir: {len(r)} obras; {sum(x['dedup'] for x in r)} novas no catálogo")
    else:
        erros = conferir(a.out, a.base)
        for e in erros:
            print("ERRO", e, file=sys.stderr)
        print("OK" if not erros else f"{len(erros)} problema(s)")
        return 1 if erros else 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
