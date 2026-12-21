"""Passa os MIDIs do piano-midi.de pelo PM2S e mede contra o próprio arquivo.

O arquivo é o seu próprio gabarito: as notas estão na grade (ticks = posição
escrita) e o rubato está no mapa de andamento (segundos = execução). O PM2S só
vê os segundos; a resposta certa são os ticks.

Uso: python -I rodar_pianomidi.py <pasta-com-.mid> <pasta-de-saida>
Grava <saida>/<nome>.pm2s.mid e <saida>/resultados.jsonl (retomável).
"""
import json
import os
import sys
import time
import warnings

warnings.filterwarnings("ignore")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import avaliar  # noqa: E402
import converter  # noqa: E402
import pretty_midi as pm  # noqa: E402


def gabarito_proprio(path):
    """(perf, g, compasso): notas em segundos (ordem início, altura) e a posição
    escrita (semínimas) de cada uma."""
    notas, ppq, comp = avaliar.notas_ticks(path)
    p = pm.PrettyMIDI(path)
    itens = sorted(
        (p.tick_to_time(on), pitch, on / ppq, (off - on) / ppq) for pitch, on, off in notas
    )
    perf = [(s, pitch) for s, pitch, _, _ in itens]
    g = [(b, d) for _, _, b, d in itens]
    return perf, g, comp


def main():
    origem, saida = sys.argv[1], sys.argv[2]
    os.makedirs(saida, exist_ok=True)
    res = os.path.join(saida, "resultados.jsonl")
    feitos = {json.loads(l)["arquivo"] for l in open(res)} if os.path.exists(res) else set()
    for f in sorted(os.listdir(origem)):
        if not f.endswith(".mid") or f.endswith("_format0.mid") or f in feitos:
            continue
        r = {"arquivo": f}
        t0 = time.time()
        try:
            src = os.path.join(origem, f)
            out = os.path.join(saida, f[:-4] + ".pm2s.mid")
            converter.pm2s(src, out)
            perf, g, comp_g = gabarito_proprio(src)
            p, comp_p, n_prev = avaliar.prever(perf, out)
            r.update(avaliar.pontuar(g, p, comp_g, comp_p, n_prev))
        except Exception as e:  # noqa: BLE001
            r["erro"] = repr(e)[:300]
        r["segundos"] = round(time.time() - t0, 1)
        with open(res, "a") as fh:
            fh.write(json.dumps(r) + "\n")
        print(f, r.get("onset_f1"), r["segundos"], flush=True)


if __name__ == "__main__":
    main()
