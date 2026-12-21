"""Compara a partitura gerada (MIDI de partitura) com o gabarito do PianoCoRe-A.

Pareamento: cada nota da execução recebe (posição, duração) em semínimas do
gabarito (score.mid) e do método. O método é pareado com a execução por altura e
tempo em segundos (o MIDI de partitura do PM2S e o da linha de base mantêm o
tempo da execução, com tolerância de 60 ms).

Medidas (por peça):
  onset_f1   F1 dos inícios (posição em semínimas) após ajuste de escala e deslocamento
  valor_acc  acerto da duração, entre as notas com início certo
  compasso   1 se o compasso (em semínimas) bate com o do gabarito, senão 0
  nivel      (fora daqui: Dart)
"""
import bisect
import json
import os
import sys

import mido
import numpy as np
import pretty_midi as pm

TOL_INICIO = 0.05  # semínimas
TOL_SEG = 0.06


def notas_ticks(path):
    """[(pitch, on_tick, off_tick)] e (ppq, compasso_em_seminimas|None)."""
    m = mido.MidiFile(path)
    notas, compasso = [], None
    for tr in m.tracks:
        t = 0
        abertas = {}
        for msg in tr:
            t += msg.time
            if msg.type == "time_signature" and compasso is None:
                compasso = msg.numerator * 4.0 / msg.denominator
            if msg.type == "note_on" and msg.velocity > 0:
                abertas.setdefault(msg.note, []).append(t)
            elif msg.type in ("note_off", "note_on"):
                if abertas.get(msg.note):
                    notas.append((msg.note, abertas[msg.note].pop(0), t))
    return notas, m.ticks_per_beat, compasso


def seg_ticks(path):
    """Tempo em segundos de cada nota do MIDI de partitura (com o mapa de tempo)."""
    p = pm.PrettyMIDI(path)
    return sorted(
        (n.pitch, n.start) for i in p.instruments for n in i.notes
    )


def perf_notas(path):
    p = pm.PrettyMIDI(path)
    return sorted(
        ((n.start, n.pitch) for i in p.instruments for n in i.notes)
    )


def gabarito(pasta):
    """Por nota da execução (ordem start,pitch): (beat, dur) ou None."""
    perf = perf_notas(os.path.join(pasta, "perf.mid"))
    notas, ppq, comp = notas_ticks(os.path.join(pasta, "score.mid"))
    notas.sort(key=lambda n: (n[1], n[0]))
    z = np.load(os.path.join(pasta, "align.npz"))
    pi, interp = z["perf_idx"], z["interpolated"]
    g = [None] * len(perf)
    for i, (pitch, on, off) in enumerate(notas):
        if i < len(pi) and not interp[i]:
            g[pi[i]] = (on / ppq, (off - on) / ppq)
    return perf, g, comp


def prever(perf, metodo_mid):
    """Por nota da execução: (beat, dur) do método ou None (nota perdida)."""
    notas, ppq, comp = notas_ticks(metodo_mid)
    # tempo em segundos de cada nota do método, na mesma ordem de notas_ticks
    segs = pm.PrettyMIDI(metodo_mid)
    por_chave = {}
    for inst in segs.instruments:
        for n in inst.notes:
            por_chave.setdefault(n.pitch, []).append(n.start)
    for v in por_chave.values():
        v.sort()
    # notas em ticks por altura, na mesma ordem de início
    tick_por_pitch = {}
    for pitch, on, off in sorted(notas, key=lambda n: (n[1], n[0])):
        tick_por_pitch.setdefault(pitch, []).append((on, off))
    usados = {}
    saida = []
    for t, pitch in perf:
        ss = por_chave.get(pitch, [])
        k = bisect.bisect_left(ss, t - TOL_SEG)
        idx = None
        while k < len(ss) and ss[k] <= t + TOL_SEG:
            if not usados.get((pitch, k)):
                idx = k
                break
            k += 1
        if idx is None:
            saida.append(None)
            continue
        usados[(pitch, idx)] = True
        on, off = tick_por_pitch[pitch][idx]
        saida.append((on / ppq, (off - on) / ppq))
    return saida, comp, sum(len(v) for v in tick_por_pitch.values())


def melhor_ajuste(g, p):
    """Escolhe escala e deslocamento que maximizam os inícios certos."""
    pares = [(a[0], b[0]) for a, b in zip(g, p) if a and b]
    if not pares:
        return 1.0, 0.0, 0
    ga = np.array([x for x, _ in pares])
    pr = np.array([y for _, y in pares])
    melhor = (-1, 1.0, 0.0)
    for esc in (1.0, 1.5, 2.0, 0.5, 2 / 3, 4.0, 0.25):
        # candidatos a deslocamento: a diferença mais comum, arredondada à grade
        d = ga - esc * pr
        off = np.round(np.median(d) * 16) / 16
        for o in (off, 0.0):
            certos = int(np.sum(np.abs(ga - (esc * pr + o)) < TOL_INICIO))
            if certos > melhor[0]:
                melhor = (certos, esc, o)
    return melhor[1], melhor[2], melhor[0]


def avaliar(pasta, metodo_mid):
    perf, g, comp_g = gabarito(pasta)
    p, comp_p, n_prev = prever(perf, metodo_mid)
    return pontuar(g, p, comp_g, comp_p, n_prev)


def acerto_na_batida(g, p):
    """Fração das notas do gabarito cuja posição DENTRO da batida está certa.

    Ignora erros de contagem de batidas (o rastreador pode pular ou duplicar uma
    batida) e mede só a figura rítmica. Escala e deslocamento são ajustados.
    """
    pares = [(a[0], b[0]) for a, b in zip(g, p) if a and b]
    n_ref = sum(1 for x in g if x)
    if not pares or not n_ref:
        return 0.0
    ga = np.array([x for x, _ in pares])
    pr = np.array([y for _, y in pares])
    melhor = 0
    for esc in (1.0, 1.5, 2.0, 0.5, 2 / 3, 4.0, 0.25):
        d = ga - esc * pr
        fr = np.mod(d, 1.0)
        # deslocamento mais comum, em passos de 1/48 de semínima
        h = np.bincount(np.round(fr * 48).astype(int) % 48, minlength=48)
        for off in (np.argmax(h) / 48.0, 0.0):
            e = np.abs(np.mod(d - off + 0.5, 1.0) - 0.5)
            melhor = max(melhor, int(np.sum(e < TOL_INICIO)))
    return melhor / n_ref


def pontuar(g, p, comp_g, comp_p, n_prev):
    n_ref = sum(1 for x in g if x)
    esc, off, _ = melhor_ajuste(g, p)
    tp = vd = n_val = 0
    for a, b in zip(g, p):
        if not (a and b):
            continue
        if abs(a[0] - (esc * b[0] + off)) < TOL_INICIO:
            tp += 1
            n_val += 1
            d = esc * b[1]
            if abs(d - a[1]) <= max(0.12 * a[1], 0.1):
                vd += 1
    prec = tp / n_prev if n_prev else 0.0
    rec = tp / n_ref if n_ref else 0.0
    f1 = 2 * prec * rec / (prec + rec) if prec + rec else 0.0
    compasso = None
    if comp_g is not None and comp_p is not None:
        compasso = int(abs(comp_p * esc - comp_g) < 0.01)
    return {
        "notas_ref": n_ref,
        "notas_prev": n_prev,
        "escala": esc,
        "deslocamento": off,
        "onset_f1": round(f1, 4),
        "onset_recall": round(rec, 4),
        "na_batida": round(acerto_na_batida(g, p), 4),
        "valor_acc": round(vd / n_val, 4) if n_val else 0.0,
        "compasso": compasso,
        "compasso_ref": comp_g,
        "compasso_prev": comp_p,
    }


if __name__ == "__main__":
    print(json.dumps(avaliar(sys.argv[1], sys.argv[2]), indent=1))
