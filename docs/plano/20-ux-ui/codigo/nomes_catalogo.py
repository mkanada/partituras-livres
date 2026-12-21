"""Limpeza dos nomes do catálogo (passo 20): compositor, título e artista.

O PDMX.csv traz parte dos textos com a codificação quebrada (UTF-8 lido como
Latin-1, com bytes perdidos: "Ð. ÐÐÐ¼ÐÑÐ¾ÐÐ"), nomes sem letra ("11", ")I"),
datas e opus no nome ("Erik Satie (1866-1925)", "Carl Czerny Op. 299"),
arranjador no lugar do compositor ("Arr. LoisCovers") e o mesmo nome escrito
de jeitos diferentes ("SCOTT JOPLIN", "Scott Joplin").

- `quebrado` e `tem_letra` reconhecem os casos;
- `textos_do_mxl` lê do próprio MusicXML o compositor e o título certos;
- `limpar_compositor` tira datas, opus, arranjador e prefixos;
- `juntar_variantes` escolhe uma grafia para cada nome;
- `limpar_obras` aplica tudo às obras do índice (build_index.py).

Módulo de tool/: o build_index.py o importa como `nomes_catalogo`.
"""
from __future__ import annotations

import html
import io
import re
import unicodedata
import zipfile
from collections import Counter, defaultdict
from typing import Callable

# UTF-8 lido como Latin-1: "Ð"/"Ñ" (cirílico) seguidos de um byte de
# continuação ou de outro Ð/Ñ; começos de 3 bytes (CJK: ã a é) e de 2 bytes
# (árabe, grego, latino estendido) seguidos de um byte de continuação.
_QUEBRA = re.compile(
    r"[ÐÑ][\u0080-\u00bf]|[ÐÑ][ÐÑ]|[\u00e3-\u00e9][\u0080-\u00bf]"
    r"|[ØÙÎÏÄÅÃ][\u0080-\u00bf]"
)


def quebrado(texto: str | None) -> bool:
    """O texto tem a marca de codificação quebrada."""
    return bool(texto) and bool(_QUEBRA.search(texto))


def tem_letra(texto: str | None) -> bool:
    """Há ao menos uma letra (de qualquer alfabeto)."""
    return any(unicodedata.category(c).startswith("L") for c in texto or "")


# --- MusicXML -----------------------------------------------------------------

def _tags(xml: str, padrao: str) -> list[str]:
    return [
        html.unescape(re.sub(r"\s+", " ", t)).strip()
        for t in re.findall(padrao, xml, re.S)
    ]


def textos_do_mxl(mxl: bytes) -> dict[str, list[str]]:
    """Do MXL (zip), os candidatos a compositor e a título, na ordem do arquivo.

    compositor: os <creator type="composer">;
    titulo: <work-title> e <movement-title>; depois os <credit-words>, do mais
    comprido ao mais curto (o título costuma ser o maior; "Обр. Зайцева",
    o arranjador, é curto).
    Só entram os que têm letra e não estão quebrados.
    """
    with zipfile.ZipFile(io.BytesIO(mxl)) as z:
        nomes = [
            n for n in z.namelist()
            if not n.startswith("META-INF") and n.endswith((".xml", ".musicxml"))
        ]
        if not nomes:
            return {"compositor": [], "titulo": []}
        xml = z.read(nomes[0]).decode("utf-8", "replace")
    bons = lambda lista: [t for t in lista if tem_letra(t) and not quebrado(t)]  # noqa: E731
    return {
        "compositor": bons(_tags(xml, r'<creator type="composer">(.*?)</creator>')),
        "titulo": bons(
            _tags(xml, r"<(?:work-title|movement-title)>(.*?)</")
            + sorted(
                _tags(xml, r"<credit-words[^>]*>(.*?)</credit-words>"),
                key=len,
                reverse=True,
            )
        ),
    }


# --- Compositor -----------------------------------------------------------------

_URL = re.compile(r"https?://\S+|www\.\S+", re.I)
_PREFIXO = re.compile(
    r"^(?:original artist\s*:|(?:written\s*(?:&|and)\s*)?composed by\s*:?|composer\s*:|music by|by)\s+",
    re.I,
)
# Daqui em diante é arranjador, editor ou transcritor: corta.
_ARRANJO = re.compile(
    r"\s*[-/,;(\[]?\s*"
    r"(?:(?i:(?<![^\W\d_])(?:arr(?:ang|ag|anj|g\b|gt\b|\b\.?)\w*|piano arrangement"
    r"|transcribed|transcription|transcriber|piano cover|cover by|edited by|editor"
    r"|realizations|revised|tr\.))"
    r"|(?<=[A-Za-z])(?:Arr(?:ang|ag)\w*|Arr\b|Transcribed|Piano arrangement|Revised|Full playthrough)"
    r"|(?i:arr\.))"
)
# Nomes que o editor de partitura põe sozinho: não dizem quem compôs.
_GENERICOS = {
    "composer", "compositor", "compositeur", "komponist", "compositore",
    "unknown", "desconhecido", "n/a", "na", "none", "artist", "arranger",
    "composer / arranger", "composer/arranger", "lyricist", "author", "name",
}
_ANO = r"(?:1[0-9]{3}|20[0-2][0-9])"
# Do primeiro ano (ou "c. 1802", ou "(18661925)") em diante: datas.
_DATA = re.compile(
    r"[\s(\[,]*(?:c\.\s*)?(?<!\d)(?:1[0-9]{3}1[0-9]{3}|" + _ANO + r")(?!\d)"
)
_ANO_SOLTO = re.compile(r"(?<!\d)(?:1[0-9]{3}1[0-9]{3}|" + _ANO + r")(?!\d)")
# Do opus ou catálogo em diante: nome de obra, não de compositor.
_OBRA = re.compile(r"\s+(?:Op\.?|Opus|BWV|Sz\.|K\.|Hob\.?|WoO)\s*\d.*$", re.I)
_PONTAS = " \t-–—,;:/|_("


def _arrumar(texto: str) -> str:
    texto = re.sub(r"\s+", " ", texto).strip(_PONTAS)
    # Parêntese que ficou aberto ou fechado sozinho.
    if texto.count("(") != texto.count(")"):
        texto = texto.replace("(", "").replace(")", "")
    return re.sub(r"\s+", " ", texto).strip(_PONTAS)


def limpar_compositor(nome: str | None) -> str:
    """O nome do compositor sem datas, opus, arranjador, endereço e prefixos.
    Quebrado, sem letra ou com uma letra só vira "" (compositor desconhecido).

    'Erik Satie (1866-1925)' -> 'Erik Satie'
    'Carl Czerny Op. 299' -> 'Carl Czerny'
    'By Toby Fox Arranged By Nickoli_dudyo' -> 'Toby Fox'
    'Arr. LoisCovers' -> ''
    """
    if not nome:
        return ""
    t = unicodedata.normalize("NFC", nome).strip()
    if quebrado(t):
        return ""
    t = _URL.sub(" ", t)
    t = _PREFIXO.sub("", t)
    m = _ARRANJO.search(t)
    if m:
        t = t[: m.start()]
    m = _DATA.search(t)
    if m:
        antes = _arrumar(t[: m.start()])
        # Ano no começo ("1871 HENRY EIKMEIER"): tira só os anos.
        t = antes if tem_letra(antes) else _ANO_SOLTO.sub(" ", t)
    t = _OBRA.sub("", t)
    t = _arrumar(t)
    if not tem_letra(t) or len(t) < 2 or t.casefold() in _GENERICOS:
        return ""
    return t


def chave_do_nome(nome: str) -> str:
    """Igual para grafias que só mudam em maiúsculas, acentos ou pontuação."""
    t = unicodedata.normalize("NFKD", nome.casefold())
    t = "".join(c for c in t if not unicodedata.combining(c))
    return re.sub(r"[\W_]+", "", t)


def _preferencia(nome: str, n: int) -> tuple:
    """A grafia escolhida: a de mais obras; no empate, a que não é toda
    maiúscula nem toda minúscula, a com mais acentos e, por fim, a menor."""
    letras = [c for c in nome if c.isalpha()]
    misto = not (all(c.isupper() for c in letras) or all(c.islower() for c in letras))
    acentos = sum(1 for c in nome if ord(c) > 127)
    return (-n, not misto, -acentos, nome)


def juntar_variantes(contagem: dict[str, int]) -> dict[str, str]:
    """{grafia: grafia escolhida} para todos os nomes de [contagem]."""
    grupos: dict[str, list[str]] = defaultdict(list)
    for nome in contagem:
        if nome:
            grupos[chave_do_nome(nome)].append(nome)
    escolha: dict[str, str] = {}
    for nomes in grupos.values():
        melhor = min(nomes, key=lambda x: _preferencia(x, contagem[x]))
        for nome in nomes:
            escolha[nome] = melhor
    return escolha


# --- As obras do índice ------------------------------------------------------------

def limpar_obras(
    obras: list[dict], ler_mxl: Callable[[str], bytes | None]
) -> dict[str, int]:
    """Arruma composer, song, title e artist de cada obra, no lugar.

    [ler_mxl] devolve os bytes do MXL de um hash (ou None). Só é chamado para
    obra com algum texto quebrado. Devolve contagens para o log.
    """
    conta = Counter()
    for o in obras:
        campos = ("composer", "song", "title", "artist")
        if any(quebrado(o.get(c)) for c in campos):
            conta["quebradas"] += 1
            mxl = ler_mxl(o["hash"])
            do_mxl = textos_do_mxl(mxl) if mxl else {"compositor": [], "titulo": []}
            if quebrado(o.get("composer")):
                o["composer"] = do_mxl["compositor"][0] if do_mxl["compositor"] else ""
                conta["compositor_do_mxl" if o["composer"] else "compositor_perdido"] += 1
            if quebrado(o.get("title")):
                o["title"] = do_mxl["titulo"][0] if do_mxl["titulo"] else None
            if quebrado(o.get("song")):
                if do_mxl["titulo"]:
                    o["song"] = do_mxl["titulo"][0]
                    conta["titulo_do_mxl"] += 1
                else:
                    o["song"] = o.get("title") or o["hash"][:12]
                    conta["titulo_perdido"] += 1
            if quebrado(o.get("artist")):
                o["artist"] = None
        limpo = limpar_compositor(o.get("composer"))
        if limpo != (o.get("composer") or ""):
            conta["compositor_limpo"] += 1
        o["composer"] = limpo
    escolha = juntar_variantes(Counter(o["composer"] for o in obras if o["composer"]))
    for o in obras:
        if o["composer"] and escolha[o["composer"]] != o["composer"]:
            o["composer"] = escolha[o["composer"]]
            conta["compositor_juntado"] += 1
    return dict(conta)
