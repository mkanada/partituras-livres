"""Arredonda início e fim das notas de um MIDI de partitura a uma grade limpa.

A grade é a mais grossa em que 97% dos inícios já caem exatamente
(semicolcheia, tercina de semicolcheia, fusa, tercina de colcheia, 1/24). Isso
tira o ruído de articulação e de humanização que vira fusas, tercinas e vozes
demais no MusicXML. Duração mínima: um passo da grade.
"""
import mido

GRADES = (4, 6, 8, 12, 24)  # passos por semínima (4 = semicolcheia)
LIMITE = 0.97


def escolher_grade(inicios, ppq):
    for g in GRADES:
        passo = ppq / g
        if inicios and sum(1 for t in inicios if abs(t / passo - round(t / passo)) < 1e-6) / len(inicios) >= LIMITE:
            return g
    return GRADES[-1]


def snap(entrada, saida):
    m = mido.MidiFile(entrada)
    ppq = m.ticks_per_beat
    inicios = []
    for tr in m.tracks:
        t = 0
        for msg in tr:
            t += msg.time
            if msg.type == "note_on" and msg.velocity > 0:
                inicios.append(t)
    g = escolher_grade(inicios, ppq)
    passo = ppq / g
    novas = []
    for tr in m.tracks:
        t = 0
        eventos = []
        abertas = {}
        for msg in tr:
            t += msg.time
            if msg.type == "note_on" and msg.velocity > 0:
                ini = round(round(t / passo) * passo)
                abertas.setdefault(msg.note, []).append((ini, len(eventos)))
                eventos.append([ini, 1, msg])
            elif msg.type in ("note_off", "note_on"):
                lista = abertas.get(msg.note)
                if lista:
                    ini, _ = lista.pop(0)
                    fim = round(round(t / passo) * passo)
                    if fim <= ini:
                        fim = round(ini + passo)
                    eventos.append([fim, 0, msg])
                else:
                    eventos.append([t, 0, msg])
            else:
                eventos.append([t, 2, msg])
        eventos.sort(key=lambda e: (e[0], e[1]))  # fim (0) antes de início (1)
        nt = mido.MidiTrack()
        ant = 0
        for tick, _, msg in eventos:
            nt.append(msg.copy(time=tick - ant))
            ant = tick
        novas.append(nt)
    m.tracks = novas
    m.save(saida)
    return g
