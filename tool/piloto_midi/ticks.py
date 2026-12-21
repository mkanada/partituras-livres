"""Converte MIDI de partitura (posição escrita nos ticks) em MusicXML e mede.

Dois conversores: music21 (quantizePost) e partitura. Medidas por arquivo:
  fiel_inicio  fração das notas do MIDI achadas no MusicXML (altura + início)
  fiel_dur     idem, com a duração dentro de 1/12 de semínima (ou 15%)
  + indicadores de legibilidade lidos do XML: vozes por pauta, tercinas,
    figuras menores que semicolcheia, ligaduras, compassos.

Uso: python ticks.py <pasta-com-.mid> <pasta-de-saida> [processos=4]
Grava <saida>/<nome>.{m21,pt}.musicxml e <saida>/resultados.jsonl (retomável).
"""
import json
import os
import re
import sys
import time
import warnings
from multiprocessing import Pool

warnings.filterwarnings("ignore")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import avaliar  # noqa: E402


def referencia(path):
    notas, ppq, _ = avaliar.notas_ticks(path)
    return [(p, on / ppq, (off - on) / ppq) for p, on, off in notas]


def fidelidade(ref, xml):
    import partitura as pt

    s = pt.load_musicxml(xml)
    na = pt.utils.music.ensure_notearray(s)
    got = {}
    for n in na:
        got.setdefault(int(n["pitch"]), []).append((float(n["onset_quarter"]), float(n["duration_quarter"])))
    for v in got.values():
        v.sort()
    ini = dur = 0
    for p, on, d in ref:
        for i, (go, gd) in enumerate(got.get(p, [])):
            if abs(go - on) < 0.02:
                ini += 1
                if abs(gd - d) <= max(1 / 12, 0.15 * d):
                    dur += 1
                got[p].pop(i)
                break
    n = len(ref) or 1
    return ini / n, dur / n


def legibilidade(xml):
    t = open(xml, errors="ignore").read()
    pautas = max(1, len(set(re.findall(r"<staff>(\d+)</staff>", t))))
    vozes = len(set(re.findall(r"<voice>(\w+)</voice>", t)))
    return {
        "vozes": vozes,
        "vozes_por_pauta": round(vozes / pautas, 2),
        "tercinas": len(re.findall(r"<time-modification>", t)),
        "menor_semicolcheia": len(re.findall(r"<type>(32nd|64th|128th|256th)</type>", t)),
        "ligaduras": len(re.findall(r'<tie type="start"', t)),
        "compassos": t.count("<measure "),
        "notas_xml": t.count("<note"),
    }


def um(args):
    mid, saida = args
    nome = os.path.basename(mid)[:-4]
    r = {"arquivo": nome + ".mid"}
    ref = referencia(mid)
    if os.environ.get("TICKS_SNAP"):
        import snap

        sn = os.path.join(saida, nome + ".snap.mid")
        r["grade"] = snap.snap(mid, sn)
        mid = sn
    r["notas_ref"] = len(ref)
    for tag in (("pt",) if os.environ.get("TICKS_SNAP") else ("m21", "pt")):
        xml = os.path.join(saida, f"{nome}.{tag}.musicxml")
        t0 = time.time()
        try:
            if not os.path.exists(xml):
                if tag == "m21":
                    import music21 as m21

                    m21.converter.parse(mid, quantizePost=True).write("musicxml", xml)
                else:
                    import partitura as pt

                    pt.save_musicxml(pt.load_score_midi(mid), xml)
            ini, dur = fidelidade(ref, xml)
            r[tag] = {"fiel_inicio": round(ini, 4), "fiel_dur": round(dur, 4),
                      "segundos": round(time.time() - t0, 1), **legibilidade(xml)}
        except Exception as e:  # noqa: BLE001
            r[tag] = {"erro": repr(e)[:200]}
    return r


def main():
    origem, saida = sys.argv[1], sys.argv[2]
    proc = int(sys.argv[3]) if len(sys.argv) > 3 else 4
    os.makedirs(saida, exist_ok=True)
    res = os.path.join(saida, "resultados.jsonl")
    feitos = {json.loads(l)["arquivo"] for l in open(res)} if os.path.exists(res) else set()
    fila = [(os.path.join(origem, f), saida) for f in sorted(os.listdir(origem))
            if f.endswith(".mid") and not f.endswith("_format0.mid") and f not in feitos]
    with Pool(proc) as pool, open(res, "a") as fh:
        for r in pool.imap_unordered(um, fila):
            fh.write(json.dumps(r) + "\n")
            fh.flush()
            print(r["arquivo"], r.get("grade"), r.get("pt", {}).get("fiel_inicio"), flush=True)


if __name__ == "__main__":
    main()
