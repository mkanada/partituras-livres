"""Mede se as notas de MIDIs caem numa grade de partitura.

Uso: python -I grade.py <pasta-com-.mid> [saida.jsonl]
Por arquivo: ppq, nº de mudanças de andamento, fórmulas de compasso, faixas,
e a fração de inícios e fins de nota em múltiplos de ppq/12 (tercinas de
colcheia) e de ppq/8 (fusas), com tolerância de 0 tick.
"""
import json
import os
import sys

import mido


def medir(path):
    m = mido.MidiFile(path)
    ppq = m.ticks_per_beat
    tempos, compassos, inicios, fins, faixas_com_notas = 0, [], [], [], 0
    for tr in m.tracks:
        t, tem = 0, False
        for msg in tr:
            t += msg.time
            if msg.type == "set_tempo":
                tempos += 1
            elif msg.type == "time_signature":
                compassos.append(f"{msg.numerator}/{msg.denominator}")
            elif msg.type == "note_on" and msg.velocity > 0:
                inicios.append(t)
                tem = True
            elif msg.type in ("note_off", "note_on"):
                fins.append(t)
        faixas_com_notas += tem

    def frac(xs, div):
        passo = ppq / div
        return sum(1 for x in xs if abs(x / passo - round(x / passo)) < 1e-6) / len(xs) if xs else 0

    return {
        "arquivo": os.path.basename(path),
        "ppq": ppq,
        "notas": len(inicios),
        "andamentos": tempos,
        "compassos": sorted(set(compassos)),
        "faixas_com_notas": faixas_com_notas,
        "inicio_grade_12": round(frac(inicios, 12), 4),
        "inicio_grade_8": round(frac(inicios, 8), 4),
        "inicio_grade_24": round(frac(inicios, 24), 4),
        "fim_grade_12": round(frac(fins, 12), 4),
    }


if __name__ == "__main__":
    pasta = sys.argv[1]
    saida = sys.argv[2] if len(sys.argv) > 2 else None
    rs = []
    for f in sorted(os.listdir(pasta)):
        if not f.endswith(".mid") or f.endswith("_format0.mid"):
            continue
        try:
            rs.append(medir(os.path.join(pasta, f)))
        except Exception as e:  # noqa: BLE001
            rs.append({"arquivo": f, "erro": repr(e)[:200]})
    if saida:
        with open(saida, "w") as fh:
            for r in rs:
                fh.write(json.dumps(r) + "\n")
    print(json.dumps(rs[:3], indent=1))
