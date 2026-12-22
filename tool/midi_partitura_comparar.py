"""Compara o MusicXML gerado de um MIDI com a partitura real da mesma obra (passo 06 do plano 22).

Medidas (todas de 0 a 1):
  - `notas_iguais`: fração das notas reais achadas no gerado com a mesma altura e início a menos
    de 0,02 semínima (cada nota gerada conta uma vez);
  - `compassos_iguais`: fração dos compassos com o mesmo conjunto de notas;
  - `figuras_iguais`: fração das notas achadas com a mesma figura escrita.

Regras: compara até o menor número de compassos escritos, contados do começo do primeiro compasso
(repetição escrita uma vez na real não derruba a comparação); ornamentos (notas de adorno, duração
zero) e ligaduras de continuação ficam de fora dos dois lados.

Uso:
  python midi_partitura_comparar.py --pares tool/pianomidi_pares.csv --gerado PASTA \
      --real-pdmx dist/medir/musicxml --real-mutopia dist/mutopia [--index dist/index.sqlite]
"""

import argparse
import bisect
import csv
import os
import sqlite3
import statistics
import sys
from dataclasses import dataclass
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
TOL_INICIO = 0.02  # semínimas


@dataclass(frozen=True)
class Nota:
    altura: int  # altura MIDI
    inicio: float  # semínimas, contadas do começo do primeiro compasso
    figura: tuple  # figura escrita: (tipo, pontos, pares (notas reais, notas normais) das quiálteras)


@dataclass
class Partitura:
    notas: list  # list[Nota], ordenada por início
    chaves: list  # início de cada nota (para bisect)
    inicios: list  # início de cada compasso
    fins: list  # fim de cada compasso


def _ler(caminho):
    from music21 import converter

    if not os.path.isfile(caminho):
        raise FileNotFoundError(f"arquivo não encontrado: {caminho}")
    return converter.parse(str(caminho))


def _figura(el):
    d = el.duration
    return (d.type, d.dots, tuple((t.numberNotesActual, t.numberNotesNormal) for t in d.tuplets))


def _partitura(caminho) -> Partitura:
    from music21 import chord, stream

    score = _ler(caminho)
    partes = list(score.parts)
    if not partes:
        raise ValueError(f"sem partes: {caminho}")
    medidas = list(partes[0].getElementsByClass(stream.Measure))
    if not medidas:
        raise ValueError(f"sem compassos: {caminho}")
    base = float(medidas[0].offset)
    inicios = [float(m.offset) - base for m in medidas]
    fins = inicios[1:] + [inicios[-1] + float(medidas[-1].highestTime)]
    notas = []
    for parte in partes:
        for el in parte.recurse().notes:
            if el.duration.isGrace or el.duration.quarterLength == 0:
                continue
            inicio = float(el.getOffsetInHierarchy(parte)) - base
            figura = _figura(el)
            # a ligadura é por altura: num acorde, a nota que continua não é ataque, as outras são
            for sub in (el.notes if isinstance(el, chord.Chord) else [el]):
                if sub.tie is not None and sub.tie.type in ("stop", "continue"):
                    continue
                notas.append(Nota(sub.pitch.midi, inicio, figura))
    notas.sort(key=lambda n: n.inicio)
    return Partitura(notas, [n.inicio for n in notas], inicios, fins)


def _no_intervalo(p: Partitura, ini: float, fim: float) -> list:
    """Notas com início em [ini, fim), com o início contado a partir de `ini`."""
    a = bisect.bisect_left(p.chaves, ini)
    b = bisect.bisect_left(p.chaves, fim)
    return [Nota(n.altura, n.inicio - ini, n.figura) for n in p.notas[a:b]]


def _casar(ref, got):
    """Pares (nota real, nota gerada) com a mesma altura e início a menos de TOL_INICIO.

    Cada nota gerada serve a uma nota real. A nota mais próxima no tempo ganha.
    """
    por_altura = {}
    for i, g in enumerate(got):
        por_altura.setdefault(g.altura, []).append((i, g))
    usadas = set()
    pares = []
    for r in ref:
        melhor, melhor_d = None, None
        for i, g in por_altura.get(r.altura, []):
            if i in usadas:
                continue
            d = abs(g.inicio - r.inicio)
            if d < TOL_INICIO and (melhor is None or d < melhor_d):
                melhor, melhor_d = i, d
        if melhor is not None:
            usadas.add(melhor)
            pares.append((r, got[melhor]))
    return pares


def comparar(xml_gerado, xml_real) -> dict:
    """Compara um MusicXML gerado com a partitura real. Devolve as três medidas e o que foi comparado.

    `notas_iguais` e `figuras_iguais` são None quando não há nota para medir. Arquivo faltando
    levanta FileNotFoundError com o caminho.
    """
    ger = _partitura(xml_gerado)
    rea = _partitura(xml_real)
    n = min(len(ger.inicios), len(rea.inicios))
    limite = min(ger.fins[n - 1], rea.fins[n - 1])
    ref = [x for x in rea.notas if x.inicio < limite]
    got = [x for x in ger.notas if x.inicio < limite]
    pares = _casar(ref, got)

    iguais = 0
    for i in range(n):
        r_c = _no_intervalo(rea, rea.inicios[i], rea.fins[i])
        g_c = _no_intervalo(ger, ger.inicios[i], ger.fins[i])
        if len(_casar(r_c, g_c)) == len(r_c) == len(g_c):
            iguais += 1

    return {
        "notas_reais": len(ref),
        "compassos_comparados": n,
        "notas_iguais": round(len(pares) / len(ref), 4) if ref else None,
        "compassos_iguais": round(iguais / n, 4),
        "figuras_iguais": (round(sum(1 for r, g in pares if r.figura == g.figura) / len(pares), 4)
                           if pares else None),
    }


# ---------------------------------------------------------------- CLI

def _pares_certos(caminho):
    with open(caminho, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha.get("certeza", "").strip() != "certa":
                continue
            ident = linha["arquivo"].strip()
            if ident.endswith(".mid"):
                ident = ident[:-4]
            yield ident, int(linha["work_id"])


def _achar_gerado(pasta: Path, ident: str) -> Path:
    for nome in (f"{ident}.musicxml", f"{ident}.mxl"):
        if (pasta / nome).is_file():
            return pasta / nome
    return pasta / f"{ident}.musicxml"  # não existe: o erro mostra este caminho


def caminho_real(index: Path, work_id: int, real_pdmx: Path, real_mutopia: Path) -> Path:
    with sqlite3.connect(f"file:{index}?mode=ro", uri=True) as con:
        linha = con.execute("select hash from works where id=?", (work_id,)).fetchone()
    if not linha:
        raise LookupError(f"work_id {work_id} não está em {index}")
    h = linha[0]
    if h.startswith("mutopia-"):
        return real_mutopia / f"{h}.mxl"
    return real_pdmx / f"{h}.musicxml"


def _fmt(v):
    if v is None:
        return "n/d"
    if isinstance(v, float):
        return f"{v:.4f}"
    return str(v)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Compara o MusicXML gerado com a partitura real de cada par certo.")
    ap.add_argument("--pares", type=Path, required=True, help="CSV arquivo,work_id,certeza")
    ap.add_argument("--gerado", type=Path, required=True, help="pasta com <arquivo>.musicxml do conversor")
    ap.add_argument("--real-pdmx", type=Path, required=True, help="pasta dist/medir/musicxml")
    ap.add_argument("--real-mutopia", type=Path, required=True, help="pasta dist/mutopia")
    ap.add_argument("--index", type=Path, default=RAIZ / "dist/index.sqlite", help="índice com a tabela works")
    a = ap.parse_args(argv)
    notas = []
    for ident, work_id in _pares_certos(a.pares):
        try:
            real = caminho_real(a.index, work_id, a.real_pdmx, a.real_mutopia)
            r = comparar(_achar_gerado(a.gerado, ident), real)
        except Exception as erro:  # um par ruim não derruba a medida
            print(f"{ident} work={work_id} ERRO: {erro}")
            continue
        print(f"{ident} work={work_id} " + " ".join(f"{k}={_fmt(v)}" for k, v in r.items()))
        if r["notas_iguais"] is not None:
            notas.append(r["notas_iguais"])
    mediana = statistics.median(notas) if notas else None
    print(f"notas_iguais_mediana={_fmt(mediana)} pares_medidos={len(notas)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
