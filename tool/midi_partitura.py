"""Lê um MIDI de partitura (já na grade) e devolve as notas em ticks inteiros.

Passo 01 do plano 22: só a leitura. Quantização, pausas e MusicXML vêm nos passos 02 a 05.

Regras:
  - Nota: note_on com velocity > 0 e o note_off (ou note_on de velocity 0) de mesma faixa,
    canal e altura. Se a mesma tecla está sobreposta, cada note_off fecha a nota mais antiga.
  - Nota aberta no fim do arquivo fecha no último tick do arquivo.
  - Nota com fim <= início ganha 1 tick.
  - `faixa` é o índice em `faixas`, que lista só as faixas com notas, na ordem do arquivo.
  - `compassos` começa sempre em tick 0; sem fórmula no arquivo, 4/4.
  - `armadura` vem da primeira meta key_signature (nº de sustenidos; negativo = bemóis).

Uso: python midi_partitura.py <arquivo.mid>
"""

import argparse
import sys
from dataclasses import dataclass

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
                armadura=armadura, faixas=faixas)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Lê um MIDI de partitura e mostra o resumo.")
    ap.add_argument("midi", help="arquivo .mid")
    args = ap.parse_args(argv)
    m = ler_midi(args.midi)
    print(f"ppq={m.ppq}")
    print(f"notas={len(m.notas)}")
    print(f"armadura={m.armadura}")
    print(f"compassos={len(m.compassos)} primeiro={m.compassos[0]}")
    print(f"faixas={m.faixas}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
