#!/usr/bin/env python3
"""Passo 10 (D14): classifica as obras de piano quanto ao risco de direitos.

Uso:
    python3 tool/direitos.py --src ~/dados/pdmx --piano dist/piano.csv \
        --out dist/direitos.csv

O PDMX marca as obras como domínio público ou CC0 conforme quem as enviou (D1).
Isso não garante nada: há trilhas de jogos, de filmes e música pop. Este script
é uma **triagem por nomes**, não um parecer: lê compositor, artista, título e
gênero de cada obra e põe numa classe:

- `dominio_publico`: compositor morto até 1955 (domínio público onde a regra é
  vida + 70 anos, como no Brasil e na UE), na lista abaixo.
- `tradicional`: tradicional, anônimo, natal, folclore sem autor.
- `protegida`: trilha de jogo, filme, TV ou desenho; pop, rock, eletrônica,
  hip-hop; ou um artista/obra da lista de protegidos.
- `original`: quem enviou diz que a composição é dele (`is_original`), sem
  marca de protegida.
- `desconhecida`: o resto (sem compositor, arranjador no lugar do compositor…).

A ordem de teste é: protegida, domínio público, tradicional, original,
desconhecida. Um arranjo de uma obra em domínio público por alguém vivo é
classificado pela obra (o arranjo enviado como CC0 é do próprio autor).

Saída: `hash,classe,motivo` por obra, e a contagem por classe.
"""

from __future__ import annotations

import argparse
import csv
import re
import sys
import unicodedata
from collections import Counter
from pathlib import Path

# Compositores mortos até 1955 (nomes normalizados, sem acento, minúsculos).
# Bartók (1945), Rachmaninoff (1943), Prokofiev (1953), Ravel (1937) e Gershwin
# (1937) estão aqui: domínio público por vida + 70; nos EUA, obras publicadas
# depois de 1930 podem ainda ser protegidas.
DOMINIO_PUBLICO = [
    "bach", "mozart", "chopin", "beethoven", "czerny", "lemoine", "duvernoy",
    "schumann", "debussy", "liszt", "schubert", "joplin", "satie", "scarlatti",
    "rameau", "pachelbel", "bartok", "handel", "haendel", "haydn",
    "mendelssohn", "brahms", "tchaikovsky", "tschaikowsky", "chaikovsky",
    "grieg", "clementi", "kuhlau", "burgmuller", "burgmueller", "diabelli",
    "gurlitt", "couperin", "purcell", "vivaldi", "telemann", "dvorak",
    "mussorgsky", "moussorgsky", "borodin", "rimsky", "albeniz", "granados",
    "faure", "saint-saens", "saint saens", "cesar franck", "bizet", "gounod",
    "offenbach", "johann strauss", "rachmaninoff", "rachmaninov", "scriabin",
    "skryabin", "glinka", "john field", "hummel", "stephen heller", "streabbog",
    "bertini", "cramer", "loeschhorn", "beyer", "hanon", "paganini", "rossini",
    "verdi", "puccini", "elgar", "holst", "mahler", "wagner", "bruckner",
    "von weber", "berlioz", "gottschalk", "nazareth", "chiquinha gonzaga",
    "ravel", "prokofiev", "gershwin", "macdowell", "reinecke", "moszkowski",
    "chaminade", "lyadov", "liadov", "arensky", "kullak", "lichner", "spindler",
    "oesten", "wohlfahrt", "kohler", "enckhausen", "boccherini", "corelli",
    "albinoni", "lully", "dandrieu", "daquin", "pergolesi", "cimarosa",
    "dussek", "field", "sibelius", "smetana", "massenet", "delibes", "lehar",
    "waldteufel", "suppe", "sousa", "foster", "lecuona", "tarrega",
    "anh. 1", "anna magdalena", "gluck", "boellmann", "widor", "vierne",
    "busoni", "godowsky", "alkan", "balakirev", "cui", "medtner",
]

TRADICIONAL = [
    "traditional", "tradicional", "traditionnel", "anonymous", "anonimo",
    "anon.", "misc traditional", "misc christmas", "folk song", "folksong",
    "christmas carol", "nursery rhyme", "hymn tune",
]

# Marcas de obra protegida: categorias do MuseScore, gêneros e nomes.
CATEGORIAS_PROTEGIDAS = [
    "misc computer games", "misc cartoons", "misc soundtrack",
    "misc television", "misc anime", "misc movies", "misc musicals",
]
GENEROS_PROTEGIDOS = {
    "soundtrack", "pop", "rock", "electronic", "hiphop", "rbfunksoul",
    "metal", "reggae", "country", "latin", "punk",
}
PROTEGIDOS = [
    "toby fox", "undertale", "deltarune", "koji kondo", "joe hisaishi",
    "hisaishi", "ghibli", "ramin djawadi", "game of thrones", "zun", "touhou",
    "pink floyd", "nobuo uematsu", "final fantasy", "kanye west",
    "billie eilish", "yugo kanno", "neople", "hans zimmer", "john williams",
    "star wars", "harry potter", "yiruma", "einaudi", "ed sheeran", "coldplay",
    "queen", "beatles", "elton john", "billy joel", "taylor swift",
    "imagine dragons", "linkin park", "adele", "bruno mars", "lewis capaldi",
    "maroon 5", "michael jackson", "abba", "disney", "alan menken",
    "howard shore", "danny elfman", "yann tiersen", "amelie", "c418",
    "minecraft", "lena raine", "yoko shimomura", "kingdom hearts",
    "hiroyuki sawano", "radwimps", "pokemon", "zelda", "super mario",
    "nintendo", "sonic", "tetris", "studio", "anime", "naruto", "one piece",
    "attack on titan", "your lie in april", "kimi no", "frozen", "moana",
    "interstellar", "inception", "pirates of the caribbean", "klaus badelt",
    "jurassic", "avengers", "marvel", "halo", "skyrim", "jeremy soule",
    "celeste", "hollow knight", "christopher larkin", "genshin", "hoyo",
    "the legend of", "zelda", "chrono", "mitsuda", "sakimoto", "shimomura",
    "uematsu", "kondo", "doki doki", "fnaf", "five nights", "the weeknd",
    "coldplay", "radiohead", "nirvana", "metallica", "green day", "eminem",
    "drake", "rihanna", "beyonce", "lady gaga", "katy perry", "justin bieber",
    "ariana grande", "olivia rodrigo", "dua lipa", "sia", "lorde",
    "twenty one pilots", "fall out boy", "panic! at the disco", "my chemical",
    "evanescence", "aerosmith", "led zeppelin", "the doors", "eagles",
    "simon & garfunkel", "bob dylan", "elvis", "stevie wonder", "whitney",
    "celine dion", "titanic", "james horner", "vangelis", "morricone",
    "nino rota", "godfather", "max richter", "philip glass", "arvo part",
    "erik wollo", "kevin macleod", "jacob collier", "rex orange", "lofi",
]


def _norm(texto: str) -> str:
    t = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode()
    return re.sub(r"\s+", " ", t.lower())


def _tem(texto: str, nomes: list[str]) -> str | None:
    for n in nomes:
        # Nome curto exige fronteira de palavra (evita "zun" em "zunda" etc.).
        if len(n) <= 5:
            if re.search(rf"(?<![a-z]){re.escape(n)}(?![a-z])", texto):
                return n
        elif n in texto:
            return n
    return None


def classificar(linha: dict) -> tuple[str, str]:
    def campo(k: str) -> str:
        v = linha.get(k, "") or ""
        return "" if v == "NA" else v

    pessoas = _norm(f"{campo('composer_name')} | {campo('artist_name')}")
    titulo = _norm(f"{campo('song_name')} | {campo('title')} | {campo('subtitle')}")
    tudo = f"{pessoas} | {titulo}"
    generos = set(_norm(campo("genres")).replace("-", " ").split())

    if (m := _tem(pessoas, CATEGORIAS_PROTEGIDAS)) is not None:
        return "protegida", f"categoria: {m}"
    if (m := _tem(tudo, PROTEGIDOS)) is not None:
        return "protegida", f"nome: {m}"
    if (m := _tem(pessoas, DOMINIO_PUBLICO)) is not None:
        return "dominio_publico", f"compositor: {m}"
    if generos & GENEROS_PROTEGIDOS:
        return "protegida", f"gênero: {','.join(sorted(generos & GENEROS_PROTEGIDOS))}"
    if (m := _tem(tudo, TRADICIONAL)) is not None or "folk" in generos and not pessoas.strip(" |"):
        return "tradicional", f"tradicional: {m or 'folk sem autor'}"
    if (m := _tem(titulo, DOMINIO_PUBLICO)) is not None:
        return "dominio_publico", f"título: {m}"
    if campo("is_original") == "True":
        return "original", "is_original"
    return "desconhecida", ""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Triagem de direitos (D14).")
    ap.add_argument("--src", type=Path, required=True, help="pasta com PDMX.csv")
    ap.add_argument("--piano", type=Path, default=Path("dist/piano.csv"))
    ap.add_argument("--out", type=Path, default=Path("dist/direitos.csv"))
    a = ap.parse_args(argv)

    with open(a.piano, newline="", encoding="utf-8") as f:
        piano = {r["hash"] for r in csv.DictReader(f)}
    csv.field_size_limit(2**31 - 1)
    saida = []
    with open(a.src.expanduser() / "PDMX.csv", newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            h = Path(linha["path"]).stem
            if h in piano:
                classe, motivo = classificar(linha)
                saida.append((h, classe, motivo))
    with open(a.out, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["hash", "classe", "motivo"])
        w.writerows(sorted(saida))
    conta = Counter(c for _, c, _ in saida)
    print(f"{len(saida)} obras de piano em {a.out}:")
    for c, n in conta.most_common():
        print(f"  {c}: {n} ({n / len(saida):.0%})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
