#!/usr/bin/env python3
"""Régua do passo 20, parte do catálogo: catalogo.py INDEX.sqlite

Imprime, uma por linha, `campo=valor`:

obras            obras no índice (não pode mudar)
comp_total       compositores na tabela composers
comp_sem_letra   compositores cujo nome não tem nenhuma letra ("11", ")I", "?")
comp_quebrados   compositores com texto de codificação quebrada ("Ð. ÐÐÐ¼ÐÑÐ¾ÐÐ")
obras_quebradas  obras com codificação quebrada em song, title, composer ou artist
comp_com_ano     compositores com ano no nome ("Erik Satie (1866-1925)")
comp_arranjo     compositores com arranjador, editor ou "composed by" no nome
comp_variantes   grupos de nomes que só diferem em maiúsculas, acentos ou pontuação

Este arquivo é da régua: não o edite.
"""
import re
import sqlite3
import sys
import unicodedata
from collections import defaultdict

# Texto UTF-8 lido como Latin-1: "Ð" ou "Ñ" seguidos de outro caractere de
# 0x80 a 0xBF, ou um par ÐÐ/ÐÑ/ÑÐ; e os começos de 3 bytes (CJK) e de 2 bytes
# (árabe, grego, latino estendido) seguidos de um byte de continuação.
_QUEBRA = re.compile(
    r"[ÐÑ][\u0080-\u00bf]|[ÐÑ][ÐÑ]|[\u00e3-\u00e9][\u0080-\u00bf]"
    r"|[ØÙÎÏÄÅÃ][\u0080-\u00bf]"
)


def quebrado(texto):
    return bool(texto) and bool(_QUEBRA.search(texto))


def tem_letra(texto):
    return any(unicodedata.category(c).startswith("L") for c in texto or "")


_ANO = re.compile(r"(?<!\d)(1[0-9]{3}|20[0-2][0-9])(?!\d)|(?<!\d)1[0-9]{3}1[0-9]{3}(?!\d)")
_ARRANJO = re.compile(
    r"\b(arr\.?|arrgt|arranged|arrangement|transcribed|transcription|cover|edited by|editor|composed by)\b",
    re.I,
)


def chave(nome):
    t = unicodedata.normalize("NFKD", nome.casefold())
    t = "".join(c for c in t if not unicodedata.combining(c))
    return re.sub(r"[\W_]+", "", t)


def main(caminho):
    con = sqlite3.connect(caminho)
    obras = con.execute("SELECT count(*) FROM works").fetchone()[0]
    nomes = [r[0] for r in con.execute("SELECT name FROM composers")]
    quebradas = 0
    for linha in con.execute("SELECT song, title, composer, artist FROM works"):
        if any(quebrado(v) for v in linha):
            quebradas += 1
    grupos = defaultdict(set)
    for n in nomes:
        k = chave(n)
        if k:
            grupos[k].add(n)
    print(f"obras={obras}")
    print(f"comp_total={len(nomes)}")
    print(f"comp_sem_letra={sum(1 for n in nomes if not tem_letra(n))}")
    print(f"comp_quebrados={sum(1 for n in nomes if quebrado(n))}")
    print(f"obras_quebradas={quebradas}")
    print(f"comp_com_ano={sum(1 for n in nomes if _ANO.search(n))}")
    print(f"comp_arranjo={sum(1 for n in nomes if _ARRANJO.search(n))}")
    print(f"comp_variantes={sum(1 for g in grupos.values() if len(g) > 1)}")


if __name__ == "__main__":
    main(sys.argv[1])
