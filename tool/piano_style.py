"""Passo 06: traços de "escrita de piano" lidos do MusicXML, sem olhar a imagem.

Para uma partitura de uma parte e duas pautas, mede como as duas pautas se
combinam no tempo (quando cada nota ataca, quantas soam juntas), se há letra e
cifra, a extensão de cada pauta e quantas marcas de expressão há por compasso.
Uma textura de hino ou de canção (duas vozes em cada pauta, as pautas atacando
juntas, letra, quase nenhuma marca) difere da escrita de piano (a mão esquerda
com ritmo próprio, extensão larga, dinâmica, pedal, dedilhado).

`tracos(xml)` devolve um dicionário de números; `motivo_nao_piano(tracos)` decide.

Uso avulso (aceita .mxl, .xml e .musicxml):
    python3 tool/piano_style.py partitura.mxl [outra.mxl ...]
"""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET
from collections import Counter, defaultdict
from statistics import mean

# Passo 06: semitons das notas naturais, a partir de C
SEMITONS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# Marcas de expressão: uma contagem por elemento destes, por compasso
MARCAS = {
    "dynamics", "articulations", "technical", "pedal", "wedge", "ornaments",
    "arpeggiate", "fermata", "words", "octave-shift", "slur", "tied",
}
# Cortes calibrados em 109 obras rotuladas olhando a partitura (docs/plano/06)
CANTO_LETRA = 0.30        # fração das notas da pauta 1 com letra
CANTO_JUNTOS = 0.70       # fração dos ataques em que as duas pautas atacam juntas
CORAL_JUNTOS = 0.75
CORAL_3_A_4 = 0.65        # fração dos ataques com 3 ou 4 notas ao todo
CORAL_EXTENSAO = 22       # semitons da pauta 1: a extensão de soprano + contralto
CORAL_EXPRESSAO = 0.20    # marcas de expressão por compasso
ARREDONDA = 4  # casas dos tempos em semínimas, para comparar inícios


def _nome(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def _filho(e: ET.Element, nome: str) -> ET.Element | None:
    for f in e:
        if _nome(f.tag) == nome:
            return f
    return None


def _texto(e: ET.Element | None, padrao: str = "") -> str:
    return (e.text or "").strip() if e is not None else padrao


def _altura(nota: ET.Element) -> int | None:
    pitch = _filho(nota, "pitch")
    if pitch is None:
        return None
    try:
        passo = SEMITONS[_texto(_filho(pitch, "step"))]
        oitava = int(_texto(_filho(pitch, "octave")))
        alter = int(float(_texto(_filho(pitch, "alter"), "0") or "0"))
    except (KeyError, ValueError):
        return None
    return oitava * 12 + passo + alter


def _partes(raiz: ET.Element) -> list[list[ET.Element]]:
    """Compassos da primeira parte (partwise ou timewise)."""
    if _nome(raiz.tag) == "score-timewise":
        medidas = []
        for m in raiz:
            if _nome(m.tag) != "measure":
                continue
            p = next((p for p in m if _nome(p.tag) == "part"), None)
            if p is not None:
                medidas.append(p)
        return [medidas]
    partes = [p for p in raiz if _nome(p.tag) == "part"]
    return [[m for m in p if _nome(m.tag) == "measure"] for p in partes[:1]]


def _notas_no_tempo(medidas: list[ET.Element]):
    """Notas com altura: (pauta, voz, início em semínimas, duração, altura, tem_letra).

    Segue <backup>/<forward> e as mudanças de <divisions>. Acorde (<chord/>)
    ataca junto com a nota anterior. Notas de ornamento (sem duração) ficam fora.
    """
    notas = []
    inicio_compasso = 0.0
    divisions = 1.0
    for medida in medidas:
        pos = 0.0
        maximo = 0.0
        ultimo = 0.0
        for e in medida:
            nome = _nome(e.tag)
            if nome == "attributes":
                d = _filho(e, "divisions")
                if d is not None and _texto(d):
                    divisions = float(_texto(d)) or 1.0
            elif nome in ("backup", "forward"):
                dur = _filho(e, "duration")
                if dur is not None and _texto(dur):
                    delta = float(_texto(dur)) / divisions
                    pos += delta if nome == "forward" else -delta
                    maximo = max(maximo, pos)
            elif nome == "note":
                dur = _filho(e, "duration")
                if dur is None or not _texto(dur):
                    continue  # nota de ornamento
                duracao = float(_texto(dur)) / divisions
                acorde = _filho(e, "chord") is not None
                inicio = ultimo if acorde else pos
                altura = _altura(e)
                if altura is not None:
                    pauta = int(_texto(_filho(e, "staff"), "1") or "1")
                    voz = _texto(_filho(e, "voice"), "1")
                    letra = _filho(e, "lyric") is not None
                    notas.append((pauta, voz, round(inicio_compasso + inicio, ARREDONDA),
                                  round(duracao, ARREDONDA), altura, letra))
                if not acorde:
                    ultimo = pos
                    pos += duracao
                    maximo = max(maximo, pos)
        inicio_compasso += maximo
    return notas


def tracos(xml: bytes) -> dict[str, float]:
    """Traços de uma partitura de uma parte e duas pautas. Vazio se não houver notas."""
    raiz = ET.fromstring(xml)
    grupos = _partes(raiz)
    medidas = grupos[0] if grupos else []
    notas = _notas_no_tempo(medidas)
    if not notas:
        return {}
    n_compassos = max(len(medidas), 1)

    marcas = Counter()
    harmonias = 0
    estrofes: set[str] = set()
    for m in medidas:
        for e in m.iter():
            nome = _nome(e.tag)
            if nome in MARCAS:
                marcas[nome] += 1
            elif nome == "lyric":
                estrofes.add(e.get("number") or e.get("name") or "1")
            elif nome == "harmony":
                harmonias += 1
            elif nome == "direction-type":
                marcas["direcao"] += 1

    por_pauta: dict[int, list] = defaultdict(list)
    for n in notas:
        por_pauta[n[0]].append(n)
    ataques: dict[int, dict[float, list]] = {1: defaultdict(list), 2: defaultdict(list)}
    for n in notas:
        if n[0] in ataques:
            ataques[n[0]][n[2]].append(n)
    t1, t2 = set(ataques[1]), set(ataques[2])
    todos = t1 | t2
    juntos = t1 & t2

    def mesma_duracao(t: float) -> bool:
        d1 = {n[3] for n in ataques[1][t]}
        d2 = {n[3] for n in ataques[2][t]}
        return d1 == d2

    por_ataque = Counter()  # nº de notas que atacam juntas, nas duas pautas
    for t in todos:
        por_ataque[len(ataques[1].get(t, [])) + len(ataques[2].get(t, []))] += 1
    n_ataques = max(len(todos), 1)

    def extensao(pauta: int) -> float:
        alturas = [n[4] for n in por_pauta.get(pauta, [])]
        return float(max(alturas) - min(alturas)) if alturas else 0.0

    def media_altura(pauta: int) -> float:
        alturas = [n[4] for n in por_pauta.get(pauta, [])]
        return float(mean(alturas)) if alturas else 0.0

    vozes = {p: {n[1] for n in por_pauta.get(p, [])} for p in (1, 2)}
    notas_p1 = len(t1) or 1
    letras = sum(1 for n in por_pauta.get(1, []) if n[5])
    duracoes = Counter(n[3] for n in notas)
    total = len(notas)
    expressao = sum(marcas[k] for k in ("dynamics", "articulations", "technical", "pedal",
                                         "wedge", "ornaments", "arpeggiate", "octave-shift"))
    return {
        "compassos": float(n_compassos),
        "notas_por_compasso": total / n_compassos,
        # as duas pautas atacando juntas
        "ataques_juntos": len(juntos) / n_ataques,
        "juntos_mesma_duracao": (sum(1 for t in juntos if mesma_duracao(t)) / len(juntos)) if juntos else 0.0,
        # textura a quatro (2 + 2 notas) e a três ou menos
        "ataques_4_notas": por_ataque[4] / n_ataques,
        "ataques_3_a_4": (por_ataque[3] + por_ataque[4]) / n_ataques,
        "ataques_1_nota": por_ataque[1] / n_ataques,
        "ataques_2_notas_na_pauta1": sum(1 for t in t1 if len(ataques[1][t]) == 2) / notas_p1,
        "vozes_pauta1": float(len(vozes[1])),
        "vozes_pauta2": float(len(vozes[2])),
        "extensao_pauta1": extensao(1),
        "extensao_pauta2": extensao(2),
        "altura_pauta1": media_altura(1),
        "altura_pauta2": media_altura(2),
        # letra e cifra
        "letra": letras / max(len(por_pauta.get(1, [])), 1),
        # várias estrofes: canto ou coral; uma só: em geral arranjo de uma canção
        "estrofes": float(len(estrofes)),
        "cifra_por_compasso": harmonias / n_compassos,
        # variedade de ritmo e marcas de expressão
        "duracoes_distintas": float(len(duracoes)),
        "curtas": sum(c for d, c in duracoes.items() if d <= 0.5) / total,
        "expressao_por_compasso": expressao / n_compassos,
        "direcoes_por_compasso": marcas["direcao"] / n_compassos,
        "ligaduras_por_compasso": (marcas["slur"] + marcas["tied"]) / n_compassos,
    }


def motivo_nao_piano(t: dict[str, float]) -> str:
    """Por que a partitura não é escrita de piano; "" se for.

    - "sem notas": nada para medir.
    - "canto": tem letra e as duas pautas andam juntas. Só a letra não basta:
      arranjos de piano de canções também a têm, mas com a mão esquerda própria.
    - "coral": três ou quatro notas por ataque, pautas juntas, extensão de voz na
      pauta 1 e quase nenhuma marca de expressão (hinos e exercícios de harmonia).
    """
    if not t:
        return "sem notas"
    if t["letra"] >= CANTO_LETRA and t["ataques_juntos"] >= CANTO_JUNTOS:
        return "canto"
    if (t["ataques_juntos"] >= CORAL_JUNTOS and t["ataques_3_a_4"] >= CORAL_3_A_4
            and t["extensao_pauta1"] <= CORAL_EXTENSAO
            and t["expressao_por_compasso"] <= CORAL_EXPRESSAO):
        return "coral"
    return ""


def main(argv: list[str]) -> int:
    from select_piano import analisa_xml, e_estrutura_piano, xml_do_mxl

    if not argv:
        print(__doc__)
        return 2
    for caminho in argv:
        with open(caminho, "rb") as f:
            dados = f.read()
        xml = xml_do_mxl(dados) if dados[:2] == b"PK" else dados
        if not e_estrutura_piano(analisa_xml(xml)):
            motivo = "estrutura (não é uma parte com duas pautas)"
        else:
            motivo = motivo_nao_piano(tracos(xml))
        print(f"{caminho}: {'não é piano: ' + motivo if motivo else 'piano'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
