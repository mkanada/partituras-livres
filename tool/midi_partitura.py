"""Lê um MIDI de partitura (já na grade) e devolve as notas em ticks inteiros.

Passos 01 a 05 do plano 22: leitura, `limpar` (grade, legato, durações, acordes), `atribuir`
(mãos, vozes, pausas e compassos), `escolher_claves`, `escolher_armadura` e `grafar` (clave,
armadura e grafia), e `para_musicxml`, `converter` (MusicXML e MXL com music21).

Regras:
  - Nota: note_on com velocity > 0 e o note_off (ou note_on de velocity 0) de mesma faixa,
    canal e altura. Se a mesma tecla está sobreposta, cada note_off fecha a nota mais antiga.
  - Nota aberta no fim do arquivo fecha no último tick do arquivo.
  - Nota com fim <= início ganha 1 tick.
  - `faixa` é o índice em `faixas`, que lista só as faixas com notas, na ordem do arquivo.
  - `compassos` começa sempre em tick 0; sem fórmula no arquivo, 4/4.
  - `armadura` vem da primeira meta key_signature (nº de sustenidos; negativo = bemóis);
    `menor` é True quando essa meta é de um tom menor.

Uso: python midi_partitura.py --midi ARQ.mid --out PASTA  (ou --src PASTA --out PASTA)
"""

import argparse
import bisect
import difflib
import glob
import heapq
import itertools
import math
import os
import re
import sys
import time
import zipfile
from dataclasses import dataclass
from fractions import Fraction
from xml.sax.saxutils import escape

import mido


@dataclass
class Nota:
    altura: int
    inicio: int
    fim: int
    faixa: int


@dataclass
class Midi:
    ppq: int
    notas: list[Nota]
    compassos: list[tuple[int, int, int]]  # (tick, numerador, denominador)
    armadura: int | None
    faixas: list[str]
    menor: bool = False


# Armadura pelo nome que o mido dá à meta key_signature. Menor tem a armadura da relativa maior.
ARMADURA = {
    "Cb": -7, "Gb": -6, "Db": -5, "Ab": -4, "Eb": -3, "Bb": -2, "F": -1, "C": 0,
    "G": 1, "D": 2, "A": 3, "E": 4, "B": 5, "F#": 6, "C#": 7,
    "Abm": -7, "Ebm": -6, "Bbm": -5, "Fm": -4, "Cm": -3, "Gm": -2, "Dm": -1, "Am": 0,
    "Em": 1, "Bm": 2, "F#m": 3, "C#m": 4, "G#m": 5, "D#m": 6, "A#m": 7,
}


def _armadura_de(nome):
    try:
        return ARMADURA[nome]
    except KeyError:
        raise ValueError(f"armadura desconhecida: {nome!r}") from None


def _pares(track, fim_arquivo):
    """(altura, início, fim) das notas de uma faixa, em ticks."""
    tick = 0
    abertas = {}  # (canal, altura) -> inícios, na ordem em que foram tocados
    pares = []
    for msg in track:
        tick += msg.time
        if msg.type == "note_on" and msg.velocity > 0:
            abertas.setdefault((msg.channel, msg.note), []).append(tick)
        elif msg.type == "note_off" or (msg.type == "note_on" and msg.velocity == 0):
            fila = abertas.get((msg.channel, msg.note))
            if fila:
                pares.append((msg.note, fila.pop(0), tick))
    for (_, altura), fila in abertas.items():
        pares.extend((altura, inicio, fim_arquivo) for inicio in fila)
    return pares


def ler_midi(caminho) -> Midi:
    mid = mido.MidiFile(caminho)
    fim_arquivo = max((sum(m.time for m in t) for t in mid.tracks), default=0)

    compassos = []
    armadura = None
    menor = False
    armadura_tick = None
    for track in mid.tracks:
        tick = 0
        for msg in track:
            tick += msg.time
            if msg.type == "time_signature":
                compassos.append((tick, msg.numerator, msg.denominator))
            elif msg.type == "key_signature" and (armadura_tick is None or tick < armadura_tick):
                armadura_tick = tick
                armadura = _armadura_de(msg.key)
                menor = msg.key.endswith("m")
    por_tick = {}
    for t, num, den in sorted(compassos, key=lambda c: c[0]):
        por_tick[t] = (t, num, den)  # no mesmo tick, vale a última
    compassos = sorted(por_tick.values())
    if not compassos or compassos[0][0] != 0:
        compassos.insert(0, (0, 4, 4))

    notas, faixas = [], []
    for track in mid.tracks:
        pares = _pares(track, fim_arquivo)
        if not pares:
            continue
        faixa = len(faixas)
        faixas.append(next((m.name for m in track if m.type == "track_name"), ""))
        notas.extend(
            Nota(altura, inicio, max(fim, inicio + 1), faixa) for altura, inicio, fim in pares
        )
    notas.sort(key=lambda n: (n.inicio, n.altura, n.faixa))

    return Midi(ppq=mid.ticks_per_beat, notas=notas, compassos=compassos,
                armadura=armadura, faixas=faixas, menor=menor)


# Passos por semínima de cada grade candidata, da mais grossa à mais fina: 4 = 1/4
# (semicolcheia), 6 = 1/6 (tercina de semicolcheia), 8 = 1/8, 12 = 1/12, 24 = 1/24.
GRADES = (4, 6, 8, 12, 24)
LIMITE_GRADE = Fraction(97, 100)
# Fins e durações usam a grade mais fina (1/24), não a dos inícios: a nota curta não vira a figura
# da grade grossa. Todas as GRADES são múltiplas de 1/24.
PASSO_FINO = Fraction(1, GRADES[-1])


def _figuras() -> list[Fraction]:
    """Figuras escritas em semínimas, pontuadas (3/2) e tercinas (2/3), de 1/24 a 6.

    Só as que são múltiplas de 1/24 (a grade fina): 1/16, 3/32 e 3/16 ficam de fora, porque uma
    duração de meio passo fino deixaria as notas seguintes fora da grade e o compasso com 1/48 a
    mais ou a menos.
    """
    base = [Fraction(2) ** k for k in range(-4, 3)]
    todas = {v * f for v in base for f in (Fraction(1), Fraction(3, 2), Fraction(2, 3))}
    return sorted(f for f in todas if (f / PASSO_FINO).denominator == 1)


FIGURAS = _figuras()
# Figuras comuns: de 1/4 para cima e sem tercina (nem fusa).
FIGURAS_COMUNS = [f for f in FIGURAS if f >= Fraction(1, 4) and f.denominator % 3 != 0]


@dataclass
class NotaLimpa:
    alturas: tuple[int, ...]
    inicio: Fraction  # em semínimas
    duracao: Fraction  # em semínimas, sempre uma figura escrita
    faixa: int


def escolher_grade(inicios) -> Fraction:
    """Passo da grade (em semínimas): o mais grosso em que ≥ 97% dos inícios caem exatamente.

    Se nenhum serve, 1/24.
    """
    inicios = list(inicios)
    for passos in GRADES:
        passo = Fraction(1, passos)
        certos = sum(1 for t in inicios if (t / passo).denominator == 1)
        if inicios and certos >= LIMITE_GRADE * len(inicios):
            return passo
    return Fraction(1, GRADES[-1])


def _passos(t: Fraction, passo: Fraction) -> int:
    """Número de passos de `t`, arredondado (metade para cima)."""
    return math.floor(t / passo + Fraction(1, 2))


def _figura_mais_perto(d: Fraction) -> Fraction:
    return min(FIGURAS, key=lambda f: (abs(f - d), f))


def _figura_ate(limite: Fraction) -> Fraction:
    return max(f for f in FIGURAS if f <= limite)


TOLERANCIA_FIM = Fraction(1, 12)  # a régua aceita 1/12 de semínima de erro na duração


def _figura_para(d: Fraction, com_tercinas: bool) -> Fraction:
    """Figura da nota. Numa peça de grade com tercina (1/6, 1/12, 1/24), é a figura mais perto de
    `d`. Noutra, uma figura comum (≥ 1/4, sem tercina nem fusa) se o erro cabe na tolerância da
    régua; senão, a figura mais perto."""
    if com_tercinas:
        return _figura_mais_perto(d)
    comum = min(FIGURAS_COMUNS, key=lambda f: (abs(f - d), f))
    return comum if abs(comum - d) <= TOLERANCIA_FIM else _figura_mais_perto(d)


def _fim_em_passos(a: int, fim: Fraction, passo: Fraction) -> int:
    """Fim de uma nota em passos finos (1/24), a partir do início `a` (também em passos finos).

    Vai para a grade da peça quando o erro cabe na tolerância da régua (1/12); senão, para a
    grade fina. Na grade da peça, a nota nunca acaba antes de um passo dela.
    """
    fino_por_passo = passo / PASSO_FINO
    na_grade = _passos(fim, passo) * fino_por_passo
    if na_grade > a and abs(na_grade * PASSO_FINO - fim) <= TOLERANCIA_FIM:
        return na_grade
    return _passos(fim, PASSO_FINO)


def limpar(midi: Midi) -> list[NotaLimpa]:
    """Notas em semínimas, na grade, com figuras escritas e acordes agrupados.

    Ordem: cortar legato na mesma mão e altura; início à grade dos inícios; fim à grade da peça
    se o erro cabe na tolerância da régua, senão à grade fina (1/24); duração de no mínimo 1/24,
    encaixada na figura (`_figura_para`) sem passar do início da próxima nota da mesma mão e
    altura; agrupar acordes (mesma mão, mesmo início e mesma duração).
    """
    if not midi.notas:
        return []
    ppq = midi.ppq
    passo = escolher_grade(Fraction(n.inicio, ppq) for n in midi.notas)
    fino_por_passo = passo / PASSO_FINO  # quantos passos finos cabem num passo da grade

    por_tecla: dict[tuple[int, int], list[tuple[Fraction, Fraction]]] = {}
    for n in midi.notas:
        chave = (n.faixa, n.altura)
        por_tecla.setdefault(chave, []).append((Fraction(n.inicio, ppq), Fraction(n.fim, ppq)))

    encaixadas = []  # (faixa, altura, início na grade, duração encaixada)
    for (faixa, altura), lista in por_tecla.items():
        # Mesmo início: fica a nota mais longa (a primeira depois de ordenar por fim decrescente).
        lista.sort(key=lambda nota: (nota[0], -nota[1]))
        unicas = []
        for ini, fim in lista:
            if not unicas or unicas[-1][0] != ini:
                unicas.append((ini, fim))
        # Legato: a nota acaba no início da próxima da mesma mão e altura.
        cortadas = []
        for i, (ini, fim) in enumerate(unicas):
            if i + 1 < len(unicas):
                fim = min(fim, unicas[i + 1][0])
            cortadas.append((ini, fim))
        # Em passos finos (1/24): o início cai na grade dos inícios; o fim, na grade da peça.
        na_grade = []
        for ini, fim in cortadas:
            a = _passos(ini, passo) * fino_por_passo
            na_grade.append((a, _fim_em_passos(a, fim, passo)))
        for i, (a, b) in enumerate(na_grade):
            if i + 1 < len(na_grade) and na_grade[i + 1][0] == a:
                continue  # a próxima nota cai no mesmo passo: ela é a que vale
            dur = max(1, b - a) * PASSO_FINO
            fig = _figura_para(dur, passo.denominator % 3 == 0)
            if i + 1 < len(na_grade):
                livre = (na_grade[i + 1][0] - a) * PASSO_FINO
                fig = min(fig, _figura_ate(livre))
            encaixadas.append((faixa, altura, a * PASSO_FINO, fig))

    acordes: dict[tuple[Fraction, int, Fraction], list[int]] = {}
    for faixa, altura, ini, dur in encaixadas:
        acordes.setdefault((ini, faixa, dur), []).append(altura)
    saida = [NotaLimpa(tuple(sorted(alturas)), ini, dur, faixa)
             for (ini, faixa, dur), alturas in acordes.items()]
    saida.sort(key=lambda n: (n.inicio, n.faixa, n.alturas))
    return saida


# --- Passo 03: mãos, vozes e pausas -------------------------------------------------------

MAOS = ("direita", "esquerda")
# 5 semitons ao redor do 60: nessa zona a nota fica na mão da nota anterior.
ZONA_MAO = range(58, 63)


@dataclass
class Som:
    """Nota ou acorde de uma voz. Início e duração em semínimas.

    `ligadas_antes` e `ligadas_depois` são as alturas que continuam de um som anterior ou seguem
    para o próximo (ligadura por altura: num acorde, uma nota pode estar ligada e outra não).
    """
    alturas: tuple[int, ...]
    inicio: Fraction
    duracao: Fraction
    ligadas_antes: frozenset = frozenset()
    ligadas_depois: frozenset = frozenset()

    @property
    def fim(self) -> Fraction:
        return self.inicio + self.duracao


@dataclass
class Pausa:
    inicio: Fraction
    duracao: Fraction
    compasso_inteiro: bool = False

    @property
    def fim(self) -> Fraction:
        return self.inicio + self.duracao


@dataclass
class Voz:
    numero: int
    eventos: list  # Som | Pausa, em ordem de início


@dataclass
class Compasso:
    inicio: Fraction
    fim: Fraction  # no último compasso de uma fórmula pode ser menor que a fórmula
    numerador: int
    denominador: int

    @property
    def duracao(self) -> Fraction:
        return self.fim - self.inicio

    @property
    def formula(self) -> str:
        return f"{self.numerador}/{self.denominador}"


@dataclass
class Pauta:
    nome: str
    vozes_por_compasso: list[list[Voz]]  # mesmo índice de Partitura.compassos
    clave: str | None = None  # 'sol' ou 'fá', escolhida por escolher_claves

    def vozes_max(self) -> int:
        return max((len(vozes) for vozes in self.vozes_por_compasso), default=0)


@dataclass
class Partitura:
    compassos: list[Compasso]
    direita: Pauta
    esquerda: Pauta
    armadura: int = 0  # nº de sustenidos (negativo = bemóis), por escolher_armadura
    menor: bool = False
    staccatos: frozenset = frozenset()  # (mão, altura, início) das notas com ponto

    def vozes_max(self) -> tuple[int, int]:
        """(máximo de vozes na direita, na esquerda)."""
        return (self.direita.vozes_max(), self.esquerda.vozes_max())


def _mao_pelo_nome(nome: str) -> str | None:
    """'right' ou 'left' no nome da faixa, tolerando erro de digitação (ex.: 'rigth')."""
    for palavra in re.findall(r"[^\W\d_]+", nome.lower()):
        for mao, alvo in (("direita", "right"), ("esquerda", "left")):
            if difflib.SequenceMatcher(None, palavra, alvo).ratio() >= 0.8:
                return mao
    return None


def _mao_por_faixa(midi: Midi, notas) -> dict[int, str] | None:
    """Mão de cada faixa quando o arquivo tem exatamente 2 faixas; None = dividir por altura."""
    if len(midi.faixas) != 2:
        return None
    nomes = [_mao_pelo_nome(nome) for nome in midi.faixas]
    if None not in nomes and nomes[0] != nomes[1]:
        return {0: nomes[0], 1: nomes[1]}
    medias = []
    for faixa in (0, 1):
        alturas = [a for n in notas if n.faixa == faixa for a in n.alturas]
        medias.append(sum(alturas) / len(alturas) if alturas else 0.0)
    direita = 0 if medias[0] >= medias[1] else 1
    return {direita: "direita", 1 - direita: "esquerda"}


def _mao_da_altura(altura: int, anterior: str) -> str:
    """Nota ≥ 60 vai para a direita, senão para a esquerda; dentro da ZONA_MAO vale a anterior."""
    if altura > ZONA_MAO[-1]:
        return "direita"
    if altura < ZONA_MAO[0]:
        return "esquerda"
    return anterior


def _juntar_mesma_nota(lista):
    """Alturas da mesma mão com mesmo início e duração viram um acorde."""
    grupos = {}
    for alturas, inicio, duracao in lista:
        grupos.setdefault((inicio, duracao), set()).update(alturas)
    return [(tuple(sorted(alt)), ini, dur) for (ini, dur), alt in sorted(grupos.items())]


def _eventos_por_mao(notas, midi: Midi):
    """{mão: [(alturas, início, duração)]}, em semínimas, sem sobreposição de mesma altura."""
    por_faixa = _mao_por_faixa(midi, notas)
    brutos = {mao: [] for mao in MAOS}
    if por_faixa is not None:
        for n in notas:
            brutos[por_faixa[n.faixa]].append((n.alturas, n.inicio, n.duracao))
    else:
        anterior = "direita"
        for _, grupo in itertools.groupby(notas, key=lambda n: n.inicio):
            mais_aguda = None  # (altura, mão): a mão do acorde anterior é a da nota mais aguda
            for n in grupo:
                divididas = {mao: [] for mao in MAOS}
                for altura in n.alturas:
                    mao = _mao_da_altura(altura, anterior)
                    divididas[mao].append(altura)
                    if mais_aguda is None or altura > mais_aguda[0]:
                        mais_aguda = (altura, mao)
                for mao, alturas in divididas.items():
                    if alturas:
                        brutos[mao].append((tuple(alturas), n.inicio, n.duracao))
            if mais_aguda is not None:
                anterior = mais_aguda[1]
    return {mao: _juntar_mesma_nota(brutos[mao]) for mao in MAOS}


def _compassos(midi: Midi, fim: Fraction) -> list[Compasso]:
    """Compassos do arquivo, até cobrir `fim`. Cada troca de fórmula começa a grade no seu tick."""
    marcas = midi.compassos
    saida = []
    for i, (tick, num, den) in enumerate(marcas):
        ultimo = i + 1 == len(marcas)
        inicio = Fraction(tick, midi.ppq)
        limite = fim if ultimo else Fraction(marcas[i + 1][0], midi.ppq)
        duracao = Fraction(4 * num, den)
        t = inicio
        while t < limite:
            f = t + duracao if ultimo else min(t + duracao, limite)
            saida.append(Compasso(t, f, num, den))
            t = f
    return saida


def _fim_na_barra(ini: Fraction, fim: Fraction, inicios: list[Fraction]) -> Fraction:
    """Excesso pequeno sobre a barra não vira pedaço ligado de 1/8 no compasso seguinte: a nota
    para na barra, se o excesso cabe na tolerância da régua."""
    j = bisect.bisect_left(inicios, fim) - 1
    if j >= 0 and ini < inicios[j] < fim and fim - inicios[j] <= TOLERANCIA_FIM:
        return inicios[j]
    return fim


def _recortar(eventos, compassos: list[Compasso]) -> list[list[Som]]:
    """Corta cada som nas barras; a parte que continua de um compasso para o outro fica ligada."""
    inicios = [c.inicio for c in compassos]
    saida = [[] for _ in compassos]
    for alturas, ini, dur in eventos:
        fim = _fim_na_barra(ini, ini + dur, inicios)
        k = max(0, bisect.bisect_right(inicios, ini) - 1)
        while k < len(compassos) and compassos[k].inicio < fim:
            c = compassos[k]
            a, b = max(ini, c.inicio), min(fim, c.fim)
            if b > a:
                saida[k].append(Som(alturas, a, b - a,
                                    frozenset(alturas) if ini < c.inicio else frozenset(),
                                    frozenset(alturas) if fim > c.fim else frozenset()))
            k += 1
    return saida


def _batida(c: Compasso) -> Fraction:
    """Grupo de batidas (em semínimas): a pausa não atravessa a fronteira desse grupo."""
    b = Fraction(4, c.denominador)
    if c.denominador == 8 and c.numerador % 3 == 0 and c.numerador > 3:
        return 3 * b  # composto: grupos de três colcheias
    if c.denominador == 4 and c.numerador % 2 == 0 and c.numerador >= 4:
        return 2 * b  # 4/4, 10/4: grupos de duas semínimas
    return b


def _cortar_pausa(a: Fraction, b: Fraction, origem: Fraction, grupo: Fraction) -> list[Pausa]:
    pontos = [a]
    p = origem + ((a - origem) // grupo + 1) * grupo
    while p < b:
        pontos.append(p)
        p += grupo
    pontos.append(b)
    return [Pausa(x, y - x) for x, y in zip(pontos, pontos[1:])]


def _pausas(sons, c: Compasso) -> list:
    """Buracos de uma voz no compasso, cortados nas batidas. Voz vazia = pausa do compasso todo."""
    if not sons:
        return [Pausa(c.inicio, c.duracao, compasso_inteiro=True)]
    grupo = _batida(c)
    saida, cursor = [], c.inicio
    for s in sons:
        if s.inicio > cursor:
            saida.extend(_cortar_pausa(cursor, s.inicio, c.inicio, grupo))
        cursor = max(cursor, s.fim)
    if c.fim > cursor:
        saida.extend(_cortar_pausa(cursor, c.fim, c.inicio, grupo))
    return saida


def _contar_figuras(duracao: Fraction) -> int:
    """Figuras escritas para uma duração (com ligaduras): decomposição gulosa."""
    n = 0
    while duracao > 0:
        n += 1
        if duracao < FIGURAS[0]:
            break
        duracao -= _figura_ate(duracao)
    return n


def _figuras_das_vozes(vozes, c: Compasso) -> int:
    total = 0
    for voz in vozes:
        total += sum(_contar_figuras(s.duracao) for s in voz)
        total += sum(1 if p.compasso_inteiro else _contar_figuras(p.duracao)
                     for p in _pausas(voz, c))
    return total


def _sobrepoe(a: Som, b: Som) -> bool:
    return a.inicio < b.fim and b.inicio < a.fim


def _ha_sobreposicao(sons) -> bool:
    """`sons` em ordem de início."""
    fim = None
    for s in sons:
        if fim is not None and s.inicio < fim:
            return True
        fim = s.fim if fim is None else max(fim, s.fim)
    return False


def _dividir_em_duas(sons):
    """Duas vozes sem sobreposição, com a mais aguda na voz 1; None se três sons se sobrepõem."""
    n = len(sons)
    vizinhos = [[j for j in range(n) if j != i and _sobrepoe(sons[i], sons[j])]
                for i in range(n)]
    cor = [None] * n
    componentes = []
    for i in range(n):
        if cor[i] is not None:
            continue
        cor[i] = 0
        comp, pilha = [i], [i]
        while pilha:
            a = pilha.pop()
            for b in vizinhos[a]:
                if cor[b] is None:
                    cor[b] = 1 - cor[a]
                    comp.append(b)
                    pilha.append(b)
                elif cor[b] == cor[a]:
                    return None  # triângulo de sobreposição: não cabe em duas vozes
        componentes.append(comp)
    for comp in componentes:
        agudas = [max(sons[i].alturas) for i in comp if cor[i] == 0]
        graves = [max(sons[i].alturas) for i in comp if cor[i] == 1]
        if agudas and graves and sum(graves) / len(graves) > sum(agudas) / len(agudas):
            for i in comp:
                cor[i] = 1 - cor[i]
    vozes = [[], []]
    for i in sorted(range(n), key=lambda i: (sons[i].inicio, sons[i].fim)):
        vozes[cor[i]].append(sons[i])
    return [v for v in vozes if v]


def _legato(sons) -> list[Som]:
    """Uma voz só. Onde dois sons se sobrepõem, o primeiro corta no ataque do seguinte; a parte
    em que os dois soam junta vira acorde, e o resto da nota mais longa segue depois.

    As ligaduras são por altura: a nota que atravessa o ataque fica ligada ao acorde e ao resto
    (não repete o ataque); a nota que ataca no meio não herda ligadura de quem a precedeu.
    """
    contador = itertools.count()  # desempate do heap, sem comparar conjuntos
    pend = [(s.inicio, s.fim, next(contador), s.alturas, frozenset(s.ligadas_antes),
             frozenset(s.ligadas_depois)) for s in sons]
    heapq.heapify(pend)
    saida = []  # (início, fim, alturas, ligadas_antes, ligadas_depois), sem sobreposição
    while pend:
        ini, fim, _, alt, li, lf = heapq.heappop(pend)
        if not saida or saida[-1][1] <= ini:
            saida.append((ini, fim, alt, li, lf))
            continue
        p_ini, p_fim, p_alt, p_li, p_lf = saida.pop()
        if p_ini < ini:
            # a parte de P antes do ataque segue no acorde: todas as suas alturas ficam ligadas
            saida.append((p_ini, ini, p_alt, p_li, frozenset(p_alt)))
            p_li = frozenset(p_alt)
        corte = min(p_fim, fim)
        acorde = tuple(sorted(set(p_alt) | set(alt)))
        acorde_li = frozenset(x for x in acorde
                              if (x in p_alt and x in p_li) or (x in alt and x in li))
        acorde_lf = frozenset(x for x in acorde
                              if (x in p_alt and (p_fim > corte or x in p_lf))
                              or (x in alt and (fim > corte or x in lf)))
        saida.append((ini, corte, acorde, acorde_li, acorde_lf))
        if p_fim > corte:
            heapq.heappush(pend, (corte, p_fim, next(contador), p_alt, frozenset(p_alt), p_lf))
        if fim > corte:
            heapq.heappush(pend, (corte, fim, next(contador), alt, frozenset(alt), lf))
    return [Som(alt, ini, fim - ini, li, lf) for ini, fim, alt, li, lf in saida]


def _vozes_do_compasso(sons, c: Compasso) -> list[list[Som]]:
    """Vozes de uma mão num compasso (no máximo 2). Divide só se isso reduz as figuras escritas."""
    if not sons:
        return [[]]
    sons = sorted(sons, key=lambda s: (s.inicio, s.fim))
    if not _ha_sobreposicao(sons):
        return [sons]
    una = [_legato(sons)]
    dividida = _dividir_em_duas(sons)
    if dividida is not None and _figuras_das_vozes(dividida, c) < _figuras_das_vozes(una, c):
        return dividida
    return una


def _em_figuras(e):
    """Um som ou pausa em figuras escritas. Duração que não é figura (ex.: 5/4, ou a parte de uma
    nota cortada na barra) vira figuras ligadas entre si, com no máximo um ponto cada: com mais
    pontos o partitura não lê o MusicXML (DOT_MULTIPLIERS tem só 4 entradas)."""
    if e.duracao in FIGURAS:
        return [e]
    partes, restante = [], e.duracao
    while restante > 0:
        f = _figura_ate(restante) if restante >= FIGURAS[0] else FIGURAS[0]
        partes.append(f)
        restante -= f
    saida, inicio = [], e.inicio
    for k, f in enumerate(partes):
        if isinstance(e, Pausa):
            saida.append(Pausa(inicio, f, e.compasso_inteiro))
        else:
            antes = e.ligadas_antes if k == 0 else frozenset(e.alturas)
            depois = e.ligadas_depois if k == len(partes) - 1 else frozenset(e.alturas)
            saida.append(Som(e.alturas, inicio, f, antes, depois))
        inicio += f
    return saida


def _voz(numero: int, sons, c: Compasso) -> Voz:
    eventos = sorted(list(sons) + _pausas(sons, c), key=lambda e: e.inicio)
    return Voz(numero, [parte for e in eventos for parte in _em_figuras(e)])


# Nota mais curta que isto, com silêncio depois, é um toque destacado. A colcheia exata seguida de
# pausa só é destacada quando se repete em tempos seguidos (`_colcheias_destacadas`): nos pares
# com partitura real, a isolada é colcheia e pausa mesmo.
LIMITE_DESTACADA = Fraction(9, 20)
SEMICOLCHEIA = Fraction(1, 4)
COLCHEIA = Fraction(1, 2)
COLCHEIA_PONTUADA = Fraction(3, 4)
COLCHEIA_DE_TERCINA = Fraction(1, 3)
STACCATO_ATE = Fraction(7, 10)  # acima disto a nota quase enche a figura: sem ponto


def _figura_destacada(ini: Fraction, dur: Fraction, livre: Fraction,
                      c: Compasso) -> Fraction | None:
    """Figura que a partitura real usa para a nota curta com silêncio até a próxima da mesma mão
    (`livre`, contado do início dela), ou None para deixar a nota como está.

    As regras saíram de 27 peças do piano-midi.de comparadas com a partitura real: até a
    semicolcheia vira colcheia, também quando sobra pausa; 3/8 de semínima com um tempo livre vira
    semínima. A figura começa na divisão dela e não passa da próxima nota nem da barra.
    """
    livre = min(livre, c.fim - ini)
    if dur >= LIMITE_DESTACADA or livre <= dur:
        return None
    pos = ini - c.inicio
    if livre in (COLCHEIA_DE_TERCINA, COLCHEIA_PONTUADA):
        cabe = dur <= livre * STACCATO_ATE and pos % 1 + livre <= 1
        return livre if cabe else None
    if pos % COLCHEIA != 0 or livre < COLCHEIA:
        return None
    if dur > SEMICOLCHEIA and livre >= 1 and pos % 1 == 0:
        return Fraction(1)
    return COLCHEIA


def _colcheias_destacadas(eventos, inicios) -> set[Fraction]:
    """Inícios das colcheias seguidas de pausa de colcheia, em dois ou mais tempos seguidos: na
    partitura real, em geral são semínimas com ponto."""
    colcheias = {ini for _, ini, dur in eventos if dur == COLCHEIA}
    outras = {ini for _, ini, dur in eventos if dur != COLCHEIA}
    proxima = dict(zip(inicios, inicios[1:]))
    sos = {i for i in colcheias - outras if proxima.get(i, i + 1) >= i + 1}
    return {i for i in sos if i + 1 in sos or i - 1 in sos}


def _destacar(eventos, compassos: list[Compasso]):
    """(eventos, {(altura, início)} das notas com ponto) de uma mão: a nota curta seguida de
    silêncio ganha a figura cheia e o staccato, nos compassos em que isso não aumenta o número de
    notas e pausas escritas."""
    inicios = sorted({ini for _, ini, _ in eventos})
    tocadas = {(ini, dur) for _, ini, dur in eventos}
    repetidas = _colcheias_destacadas(eventos, inicios)
    barras = [c.inicio for c in compassos]
    por_compasso = [([], [], set()) for _ in compassos]  # (como estava, destacado, pontos)
    for alturas, ini, dur in eventos:
        k = max(0, bisect.bisect_right(barras, ini) - 1)
        antes, depois, pontos = por_compasso[k]
        antes.append((alturas, ini, dur))
        j = bisect.bisect_right(inicios, ini)
        proxima = inicios[j] if j < len(inicios) else compassos[k].fim
        figura = None
        c = compassos[k]
        if ini in repetidas and (ini - c.inicio) % 1 == 0 and ini + 1 <= c.fim:
            figura = Fraction(1)
        # A última de quatro ou mais notas iguais e seguidas soa como as outras: não é destacada.
        elif not all((ini - n * dur, dur) in tocadas for n in (1, 2, 3)):
            figura = _figura_destacada(ini, dur, proxima - ini, c)
        depois.append((alturas, ini, figura or dur))
        if figura and dur <= figura * STACCATO_ATE:
            pontos.update((a, ini) for a in alturas)
    saida, marcas = [], set()
    for c, (antes, depois, pontos) in zip(compassos, por_compasso):
        if antes == depois:
            saida += antes
            continue
        novos = _juntar_mesma_nota(depois)
        figuras = [_figuras_das_vozes(_vozes_do_compasso(sons, c), c) for sons in (
            [Som(alt, ini, min(dur, c.fim - ini)) for alt, ini, dur in lista]
            for lista in (antes, novos))]
        if figuras[1] <= figuras[0]:
            saida += novos
            marcas |= pontos
        else:
            saida += antes
    return saida, marcas


def atribuir(notas, midi: Midi, staccato: bool = False) -> Partitura:
    """Mãos, vozes e pausas. `notas` é a saída de `limpar(midi)`. Com `staccato`, a nota curta
    seguida de silêncio vira figura cheia com ponto (`_destacar`).

    Duas faixas com "right" e "left" no nome (ou, sem nome, a de média mais aguda é a direita)
    dividem as mãos por faixa. Outros casos dividem por altura: acima de 62 direita, abaixo de
    58 esquerda, e de 58 a 62 segue a mão da nota anterior.
    """
    fim = max((n.inicio + n.duracao for n in notas), default=Fraction(0))
    compassos = _compassos(midi, fim)
    eventos = _eventos_por_mao(notas, midi)
    pautas = {}
    pontos = set()
    for mao in MAOS:
        if staccato:
            eventos[mao], marcas = _destacar(eventos[mao], compassos)
            pontos |= {(mao, altura, ini) for altura, ini in marcas}
        por_compasso = _recortar(eventos[mao], compassos)
        vozes_por_compasso = []
        for c, sons in zip(compassos, por_compasso):
            vozes = _vozes_do_compasso(sons, c)
            vozes_por_compasso.append([_voz(k + 1, v, c) for k, v in enumerate(vozes)])
        pautas[mao] = Pauta(mao, vozes_por_compasso)
    return Partitura(compassos, pautas["direita"], pautas["esquerda"],
                     staccatos=frozenset(pontos))


# --- Passo 04: clave, armadura e grafia ---------------------------------------------------

DO_CENTRAL = 60
LETRAS = ("C", "D", "E", "F", "G", "A", "B")
PC_LETRA = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}  # classe da letra natural
ALTERACAO = {"": 0, "#": 1, "b": -1}
# Ordem em que a armadura altera as letras: F C G D A E B com sustenido, B E A D G C F com bemol.
ORDEM_SUSTENIDOS = "FCGDAEB"
ORDEM_BEMOIS = "BEADGCF"
# Tônica do tom maior de cada armadura: (letra, alteração).
TONICA_MAIOR = {
    0: ("C", ""), 1: ("G", ""), 2: ("D", ""), 3: ("A", ""), 4: ("E", ""), 5: ("B", ""),
    6: ("F", "#"), 7: ("C", "#"),
    -1: ("F", ""), -2: ("B", "b"), -3: ("E", "b"), -4: ("A", "b"), -5: ("D", "b"),
    -6: ("G", "b"), -7: ("C", "b"),
}
NATURAIS = {pc: (letra, "") for letra, pc in PC_LETRA.items()}
# Cromáticas (classe não natural): (nome com sustenido, nome com bemol).
CROMATICAS = {
    1: (("C", "#"), ("D", "b")), 3: (("D", "#"), ("E", "b")), 6: (("F", "#"), ("G", "b")),
    8: (("G", "#"), ("A", "b")), 10: (("A", "#"), ("B", "b")),
}


def _alteracao(delta: int) -> str | None:
    """'', '#' ou 'b' para um desvio de -1, 0 ou +1 semitom; None para os outros."""
    return {0: "", 1: "#", -1: "b"}.get((delta + 6) % 12 - 6)


def _assinatura(armadura: int) -> dict[str, str]:
    """Letras alteradas pela armadura, com a alteração de cada uma."""
    if armadura > 0:
        return {letra: "#" for letra in ORDEM_SUSTENIDOS[:armadura]}
    return {letra: "b" for letra in ORDEM_BEMOIS[:-armadura]}


def _escala(armadura: int, menor: bool) -> dict[int, tuple[str, str]]:
    """{classe de altura: (letra, alteração)} dos graus da escala.

    Tom maior: os 7 graus do tom. Menor: os da relativa maior (mesma armadura) mais o sensível,
    um semitom abaixo da tônica, alterado artificialmente. Sensível que pedisse dobrado
    (D# menor: Dó##) fica de fora e é escrito como nota cromática.
    """
    letra_t, alt_t = TONICA_MAIOR[armadura]
    inicio = LETRAS.index(letra_t)
    assinatura = _assinatura(armadura)
    escala = {}
    for i in range(7):
        letra = LETRAS[(inicio + i) % 7]
        alt = assinatura.get(letra, "")
        escala[(PC_LETRA[letra] + ALTERACAO[alt]) % 12] = (letra, alt)
    if menor:
        # Relativa menor: três semitons abaixo da tônica maior; a sua letra é a 6ª do tom maior.
        pc_tonica = (PC_LETRA[letra_t] + ALTERACAO[alt_t] - 3) % 12
        pc_sensivel = (pc_tonica - 1) % 12
        letra_sensivel = LETRAS[(inicio + 5 - 1) % 7]
        alt_sensivel = _alteracao(pc_sensivel - PC_LETRA[letra_sensivel])
        if alt_sensivel is not None:
            escala[pc_sensivel] = (letra_sensivel, alt_sensivel)
    return escala


def grafar(altura: int, armadura: int, contexto: int | None,
           menor: bool = False) -> tuple[str, str]:
    """(letra, alteração) de uma altura na armadura; alteração é '#', 'b' ou '' (sem).

    Nota da escala do tom usa o nome da escala. Cromática: com sustenido se a armadura tem
    sustenidos, com bemol se tem bemóis; em dó maior, sustenido subindo e bemol descendo, pela
    altura anterior da mesma voz (`contexto`; sem anterior, ou repetida, sustenido). Não grafa
    a oitava: ela não sai daqui (Dó♭ de 59 é Dó4, não Dó3), quem escreve a nota a calcula.
    """
    pc = altura % 12
    escala = _escala(armadura, menor)
    if pc in escala:
        return escala[pc]
    if pc in NATURAIS:
        return NATURAIS[pc]
    if armadura > 0:
        sustenido = True
    elif armadura < 0:
        sustenido = False
    else:
        sustenido = contexto is None or contexto <= altura
    return CROMATICAS[pc][0 if sustenido else 1]


def escolher_claves(partitura: Partitura) -> None:
    """Clave de cada pauta (`Pauta.clave`, 'sol' ou 'fá').

    Direita em sol e esquerda em fá. A clave inverte só se mais de 70% das notas da pauta ficam
    a mais de uma oitava do lado errado do dó central: abaixo de 48 na direita, acima de 72 na
    esquerda.
    """
    for pauta, padrao in ((partitura.direita, "sol"), (partitura.esquerda, "fá")):
        alturas = [a for c in pauta.vozes_por_compasso for voz in c for e in voz.eventos
                   if isinstance(e, Som) for a in e.alturas]
        if padrao == "sol":
            fora = sum(1 for a in alturas if a < DO_CENTRAL - 12)
        else:
            fora = sum(1 for a in alturas if a > DO_CENTRAL + 12)
        invertida = bool(alturas) and 10 * fora > 7 * len(alturas)
        pauta.clave = ("fá" if padrao == "sol" else "sol") if invertida else padrao


def _pares_de_semitom(partitura: Partitura) -> list[tuple[int, int]]:
    """Classes de altura (a, b) de cada par de notas que se sucedem por um semitom, de um
    ataque para o seguinte (as duas mãos juntas; ligadas não são ataques)."""
    ataques: dict[Fraction, set[int]] = {}
    for pauta in (partitura.direita, partitura.esquerda):
        for c in pauta.vozes_por_compasso:
            for voz in c:
                for e in voz.eventos:
                    if isinstance(e, Som):
                        novas = [a for a in e.alturas if a not in e.ligadas_antes]
                        if novas:
                            ataques.setdefault(e.inicio, set()).update(novas)
    grupos = [ataques[t] for t in sorted(ataques)]
    return [(x % 12, y % 12) for antes, depois in zip(grupos, grupos[1:])
            for x in antes for y in depois if abs(x - y) == 1]


def escolher_armadura(partitura: Partitura, midi: Midi) -> None:
    """Armadura e modo em `partitura.armadura` e `partitura.menor`.

    Vale a armadura do arquivo. Sem ela, a dos 15 tons (de -7 a 7) em que mais pares de semitom
    caem dentro da escala; empate vai para a de menos acidentes.
    """
    if midi.armadura is not None:
        partitura.armadura, partitura.menor = midi.armadura, midi.menor
        return
    pares = _pares_de_semitom(partitura)

    def pontos(armadura: int) -> int:
        escala = _escala(armadura, False)
        return sum(1 for a, b in pares if a in escala and b in escala)

    partitura.armadura = min(range(-7, 8), key=lambda k: (-pontos(k), abs(k), k))
    partitura.menor = False


# --- Passo 05: MusicXML e MXL -------------------------------------------------------------

def _elemento(e, armadura: int, menor: bool, anterior: int | None, ponto: bool = False):
    """Nota, acorde ou pausa do music21 para um evento. `anterior`: altura da nota anterior da voz.
    `ponto`: com staccato."""
    from music21 import articulations, chord, duration, note, pitch, tie

    dur = duration.Duration(e.duracao)
    if isinstance(e, Pausa):
        el = note.Rest()
        el.duration = dur
        return el
    nomes = []
    for altura in e.alturas:
        letra, alt = grafar(altura, armadura, anterior, menor)
        oitava = (altura - ALTERACAO[alt]) // 12 - 1  # Dó♭ de 59 é Dó4, não Dó3
        sinal = {"": "", "#": "#", "b": "-"}[alt]
        nomes.append(pitch.Pitch(f"{letra}{sinal}{oitava}"))
    el = note.Note(nomes[0]) if len(nomes) == 1 else chord.Chord(nomes)
    el.duration = dur
    if ponto:
        el.articulations.append(articulations.Staccato())
    # ligadura por altura: cada nota do acorde leva a sua (a ordem de el.notes é a de nomes)
    for nota, altura in zip([el] if len(nomes) == 1 else el.notes, e.alturas):
        antes, depois = altura in e.ligadas_antes, altura in e.ligadas_depois
        if antes and depois:
            nota.tie = tie.Tie("continue")
        elif antes:
            nota.tie = tie.Tie("stop")
        elif depois:
            nota.tie = tie.Tie("start")
    # O music21 funde três tercinas iguais se `el.tie` existe, e num acorde basta uma nota ligada
    # para isso: as outras perderiam o ataque. Com a figura dada como escolhida, ele não funde.
    alturas = set(e.alturas)
    if any(ligadas and not alturas <= set(ligadas)
           for ligadas in (e.ligadas_antes, e.ligadas_depois)):
        _ = el.duration.components  # calcula a figura antes de travá-la
        el.duration.expressionIsInferred = False
    return el


def para_musicxml(partitura: Partitura):
    """`music21.stream.Score`: uma parte de piano com duas pautas (direita em cima, esquerda embaixo).

    Cada compasso tem uma `Voice` por voz da pauta. As figuras vêm das durações já encaixadas;
    a grafia, de `grafar` com a armadura e o modo da partitura. Depois do `makeNotation` as vozes
    são renumeradas 1..n em cada compasso (o music21 grava a voz 0, e o Verovio descarta as
    pausas por isso).
    """
    from music21 import clef, key, layout, meter, stream

    sc = stream.Score()
    pautas = []
    for pauta, padrao in ((partitura.direita, "sol"), (partitura.esquerda, "fá")):
        ps = stream.PartStaff()
        ps.partName = "Piano"
        pautas.append(ps)
        clave = pauta.clave or padrao
        formula_anterior = None
        for k, c in enumerate(partitura.compassos):
            m = stream.Measure(number=k + 1)
            if k == 0:
                m.insert(0, clef.TrebleClef() if clave == "sol" else clef.BassClef())
                ks = key.KeySignature(partitura.armadura)
                ks.mode = "minor" if partitura.menor else "major"
                m.insert(0, ks)
            if (c.numerador, c.denominador) != formula_anterior:
                m.insert(0, meter.TimeSignature(c.formula))
                formula_anterior = (c.numerador, c.denominador)
            for voz in pauta.vozes_por_compasso[k]:
                v = stream.Voice(id=voz.numero)
                anterior = None
                for e in voz.eventos:
                    ponto = (isinstance(e, Som) and not e.ligadas_antes and not e.ligadas_depois
                             and all((pauta.nome, a, e.inicio) in partitura.staccatos
                                     for a in e.alturas))
                    v.insert(e.inicio - c.inicio, _elemento(
                        e, partitura.armadura, partitura.menor, anterior, ponto))
                    if isinstance(e, Som):
                        anterior = min(e.alturas)
                m.insert(0, v)
            ps.append(m)
        sc.insert(0, ps)
    sc.insert(0, layout.StaffGroup(pautas, name="Piano", symbol="brace", barTogether=True))
    sc.makeNotation(inPlace=True)
    for parte in sc.parts:
        for m in parte.getElementsByClass(stream.Measure):
            for numero, v in enumerate(m.voices, start=1):
                v.id = numero
    return sc


def _pausas_visiveis(texto: str) -> str:
    """O makeNotation põe pausas de preenchimento invisíveis (print-object="no"); o Verovio as
    lê como espaço, e a régua não as vê. Ficam visíveis."""
    return texto.replace('<note print-object="no"', "<note")


def _sem_variacao(texto: str) -> str:
    """Tira o que o music21 muda a cada conversão (id sorteado das partes e a data): a mesma
    partitura gera os mesmos bytes. O app baixa de novo a obra cujo CRC mudou (D23)."""
    for n, ident in enumerate(re.findall(r'<score-part id="([^"]+)"', texto), start=1):
        texto = texto.replace(f'"{ident}"', f'"P{n}"')
    return re.sub(r"\s*<encoding-date>[^<]*</encoding-date>", "", texto)


def _gravar_mxl(xml: str, caminho_mxl: str, nome: str) -> None:
    container = ('<?xml version="1.0" encoding="UTF-8"?>\n<container>\n  <rootfiles>\n'
                 f'    <rootfile full-path="{escape(nome)}.musicxml" '
                 'media-type="application/vnd.recordare.musicxml+xml"/>\n'
                 '  </rootfiles>\n</container>\n')
    with zipfile.ZipFile(caminho_mxl, "w", zipfile.ZIP_DEFLATED) as z:
        for interno, dados in (("META-INF/container.xml", container), (f"{nome}.musicxml", xml)):
            z.writestr(zipfile.ZipInfo(interno, (1980, 1, 1, 0, 0, 0)), dados.encode("utf-8"),
                       zipfile.ZIP_DEFLATED)


def converter(entrada, saida_dir, staccato: bool = False, prefixo: str = "") -> dict:
    """Grava `<prefixo><nome>.musicxml` e `.mxl` de um MIDI em `saida_dir`. Com `staccato`, a nota
    curta seguida de silêncio vira figura cheia com ponto; sem ele, as durações são as do MIDI (é
    a versão que a régua mede).

    Devolve `notas_midi` (notas lidas), `notas_xml` (cabeças de nota escritas, ligadas inclusive),
    `segundos`, `tamanho_kb` (do .musicxml), `grade` (passo da grade, ex.: "1/24") e `vozes_max`
    (o maior número de vozes numa pauta). Erro não sai: devolve `{'erro': ...}`.
    """
    inicio = time.perf_counter()
    try:
        midi = ler_midi(entrada)
        partitura = atribuir(limpar(midi), midi, staccato)
        if not partitura.compassos:
            raise ValueError("MIDI sem compassos")
        escolher_claves(partitura)
        escolher_armadura(partitura, midi)
        sc = para_musicxml(partitura)
        os.makedirs(saida_dir, exist_ok=True)
        nome = prefixo + os.path.splitext(os.path.basename(entrada))[0]
        caminho_xml = os.path.join(saida_dir, nome + ".musicxml")
        sc.write("musicxml", fp=caminho_xml)
        with open(caminho_xml, encoding="utf-8") as fh:
            xml = _sem_variacao(_pausas_visiveis(fh.read()))
        with open(caminho_xml, "w", encoding="utf-8") as fh:
            fh.write(xml)
        _gravar_mxl(xml, os.path.join(saida_dir, nome + ".mxl"), nome)
        passo = escolher_grade(Fraction(n.inicio, midi.ppq) for n in midi.notas)
        return {
            "notas_midi": len(midi.notas),
            "notas_xml": xml.count("<pitch>"),
            "segundos": round(time.perf_counter() - inicio, 2),
            "tamanho_kb": round(os.path.getsize(caminho_xml) / 1024, 1),
            "grade": str(passo),
            "vozes_max": max(partitura.vozes_max()),
            "staccatos": xml.count("<staccato"),
        }
    except Exception as erro:  # um MIDI ruim não derruba o lote
        return {"erro": f"{type(erro).__name__}: {erro}"}


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Converte MIDI de partitura em MusicXML e MXL.")
    origem = ap.add_mutually_exclusive_group(required=True)
    origem.add_argument("--midi", metavar="ARQ", help="um arquivo .mid")
    origem.add_argument("--src", metavar="PASTA", help="todos os .mid da pasta")
    ap.add_argument("--out", required=True, metavar="PASTA", help="pasta de saída")
    args = ap.parse_args(argv)
    arquivos = [args.midi] if args.midi else sorted(glob.glob(os.path.join(args.src, "*.mid")))
    ruins = 0
    for arquivo in arquivos:
        r = converter(arquivo, args.out)
        nome = os.path.basename(arquivo)
        if "erro" in r:
            ruins += 1
            print(f"{nome}: ERRO {r['erro']}")
        else:
            print(f"{nome}: " + " ".join(f"{k}={v}" for k, v in r.items()))
    return 1 if ruins else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
