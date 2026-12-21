"""Converte MIDI de execução em partitura (MusicXML) por dois métodos.

  base : linha de base. Tempo constante (o do arquivo), grade de 1/16 de
         semínima. Sem rastreio de batidas.
  pm2s : PM2S (Liu et al., ISMIR 2022): rastreio de batidas, compasso,
         tonalidade e mão; o MIDI de partitura sai quantizado em batidas.

Uso: python -I converter.py <metodo> <perf.mid> <saida-pasta>
Grava <saida>/<metodo>.mid (MIDI de partitura) e <saida>/<metodo>.musicxml.
"""
import os
import sys

import mido
import partitura as pt

AQUI = os.path.dirname(os.path.abspath(__file__))
PM2S_SRC = os.path.join(AQUI, "..", "..", "dist", "piloto-midi", "pm2s_src")


def base_grade(perf_mid, saida_mid, ppq=480, grade=16):
    """Grade fixa de 1/16 de semínima, no tempo do arquivo (120 bpm se não houver)."""
    m = mido.MidiFile(perf_mid)
    tempo = 500000
    for tr in m.tracks:
        for msg in tr:
            if msg.type == "set_tempo":
                tempo = msg.tempo
                break
    # ticks do arquivo -> semínimas pelo tempo; passo de 1/4 de semínima
    out = mido.MidiFile(ticks_per_beat=ppq)
    tr = mido.MidiTrack()
    out.tracks.append(tr)
    tr.append(mido.MetaMessage("time_signature", numerator=4, denominator=4))
    tr.append(mido.MetaMessage("set_tempo", tempo=500000))
    eventos = []
    for t in m.tracks:
        abs_t = 0
        for msg in t:
            abs_t += msg.time
            if msg.type in ("note_on", "note_off"):
                # tempo em segundos (aproximado: tempo constante)
                seg = mido.tick2second(abs_t, m.ticks_per_beat, tempo)
                semi = seg * 2.0  # 120 bpm: 2 semínimas por segundo
                tick = round(semi * grade / 4) * (ppq // (grade // 4))
                on = msg.type == "note_on" and msg.velocity > 0
                eventos.append((tick, 1 if on else 0, msg.note))
    eventos.sort(key=lambda e: (e[0], e[1]))
    abertas = {}
    notas = []
    for tick, on, nota in eventos:
        if on:
            abertas[nota] = tick
        else:
            ini = abertas.pop(nota, None)
            if ini is None:
                continue
            notas.append((ini, max(tick, ini + ppq // (grade // 4)), nota))
    ultimo = 0
    msgs = []
    for ini, fim, nota in notas:
        msgs.append((ini, "note_on", nota))
        msgs.append((fim, "note_off", nota))
    msgs.sort(key=lambda e: (e[0], 0 if e[1] == "note_off" else 1))
    for tick, tipo, nota in msgs:
        tr.append(mido.Message(tipo, note=nota, velocity=64, time=tick - ultimo))
        ultimo = tick
    out.save(saida_mid)


def pm2s(perf_mid, saida_mid):
    sys.path.insert(0, os.path.abspath(PM2S_SRC))
    from pm2s.pm2s import CRNNJointPM2S

    import pretty_midi

    fim = pretty_midi.PrettyMIDI(perf_mid).get_end_time()
    CRNNJointPM2S().convert(
        perf_mid, saida_mid, end_time=fim, include_time_signature=True, include_key_signature=True
    )


def mid_para_musicxml(score_mid, saida_xml):
    s = pt.load_score_midi(score_mid)
    pt.save_musicxml(s, saida_xml)


def main():
    metodo, perf, pasta = sys.argv[1:4]
    os.makedirs(pasta, exist_ok=True)
    mid = os.path.join(pasta, metodo + ".mid")
    if metodo == "base":
        base_grade(perf, mid)
    elif metodo == "pm2s":
        pm2s(perf, mid)
    else:
        sys.exit("método desconhecido")
    mid_para_musicxml(mid, os.path.join(pasta, metodo + ".musicxml"))


if __name__ == "__main__":
    main()
