#!/usr/bin/env python3
"""Métodos do Mutopia (passo 23): um livro de muitas peças vira uma obra por peça, na ordem do
livro, com o número da lição.

Cada método tem um CSV em tool/metodos/ (colunas peca, licao, titulo, compositor) com uma linha
por peça, na ordem em que aparecem no livro. `tool/mutopia.py` chama `montar`, que escreve um
`.ly` por peça com os `\\include` já expandidos (o `ly2mxml` não resolve includes aninhados) e um
`\\header` próprio, de onde saem o título, o compositor e o crédito no MusicXML.

A posição da peça no CSV dá o identificador (`mutopia-<id>-<posição>`): **não reordene nem
apague linhas depois de publicar**.
"""

from __future__ import annotations

import csv
import re
from dataclasses import dataclass, field
from pathlib import Path

PASTA = Path(__file__).resolve().parent / "metodos"
_INCLUDE = re.compile(r'^\s*\\include\s+"([^"]+)"')


@dataclass(frozen=True)
class Metodo:
    nome: str  # como o app mostra
    pecas: str  # CSV em tool/metodos/
    partitura: str  # a partitura de cada peça dentro das fontes, com {peca}
    cabecalho: dict[str, str]  # campos do \header comuns a todas as peças
    # (expressão, troca) no texto montado: código antigo que o LilyPond atual recusa
    remendos: tuple[tuple[str, str], ...] = ()
    # peça -> o que difere do MIDI, conferido à mão: entra mesmo sem bater
    aceitas: dict[str, str] = field(default_factory=dict)


METODOS = {
    "1938": Metodo(
        nome="Clementi: Art of Playing on the Piano Forte, op. 42",
        pecas="clementi-op42.csv",
        partitura="clementi-op42-lys/ilys/clementi-op42-lyt-{peca}.ily",
        cabecalho={
            "maintainer": "Javier Ruiz-Alma",
            "source": "Clementi, Banger, Hyde, Collard and Davis; London [1803] (Sibley Music "
                      "Library); Gera: C.G. Menzel, n.d. [1820] (Bavarian State Library)",
            "copyright": "Creative Commons Attribution-ShareAlike 4.0",
            "footer": "Mutopia-2014/02/18-1938",
        },
        # só posiciona texto no desenho; `ly:make-simple-closure` saiu no LilyPond 2.24
        remendos=((r"(?s)centermarkup = \{.*?\n\}", "centermarkup = {}"),),
        aceitas={
            "L27-haydn": "172 de 173 notas: a que falta no MIDI está escrita no livro (Ré5, c. 9)",
            "L28-haydn": "todas as 2580 notas; 8 durações do MIDI são 106 ticks, não 96",
            "L33-handel": "318 de 319 notas: um Sol5 (c. 28) sai noutro instante no MIDI",
        },
    ),
}


def expandir(arquivo: Path, raiz: Path, vistos: set[Path]) -> str:
    """O texto de [arquivo] com os `\\include` de dentro de [raiz] no lugar, cada um uma vez.
    Include que não está nas fontes (os do próprio LilyPond) fica como está."""
    saida = []
    for linha in arquivo.read_text("utf-8", "replace").splitlines():
        m = _INCLUDE.match(linha)
        if m:
            alvo = (arquivo.parent / m[1]).resolve()
            if alvo.is_relative_to(raiz) and alvo.is_file():
                if alvo not in vistos:
                    vistos.add(alvo)
                    saida.append(expandir(alvo, raiz, vistos))
                continue
        elif linha.lstrip().startswith("\\version") or "'relative-includes" in linha:
            continue
        saida.append(linha)
    return "\n".join(saida)


def _cadeia(texto: str) -> str:
    """Texto como cadeia do LilyPond."""
    return '"' + texto.replace("\\", "\\\\").replace('"', '\\"') + '"'


def pecas(metodo: Metodo) -> list[dict]:
    with open(PASTA / metodo.pecas, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def montar(metodo: Metodo, fontes: Path, destino: Path) -> list[tuple[Path, dict]]:
    """Escreve em [destino] um `.ly` por peça do método e devolve, na ordem do livro,
    (arquivo, {peca, titulo, compositor, licao, posicao, metodo})."""
    raiz = fontes.resolve()
    destino.mkdir(parents=True, exist_ok=True)
    feitas = []
    for posicao, p in enumerate(pecas(metodo), 1):
        texto = expandir(raiz / metodo.partitura.format(peca=p["peca"]), raiz, set())
        for padrao, troca in metodo.remendos:
            texto = re.sub(padrao, troca, texto)
        campos = {"title": p["titulo"], "composer": p["compositor"], **metodo.cabecalho}
        cabecalho = "".join(f"  {c} = {_cadeia(v)}\n" for c, v in campos.items())
        ly = destino / f"{posicao:03d}-{p['peca']}.ly"
        ly.write_text(f'\\version "2.16.1"\n\\header {{\n{cabecalho}}}\n{texto}\n',
                      encoding="utf-8")
        feitas.append((ly, {**p, "posicao": str(posicao), "metodo": metodo.nome}))
    return feitas
