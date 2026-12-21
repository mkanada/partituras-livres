"""Recalcula as medidas de resultados.jsonl a partir dos MIDIs já gravados."""
import json
import os
import sys
import warnings

warnings.filterwarnings("ignore")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import avaliar  # noqa: E402

pasta = sys.argv[1]
linhas = [json.loads(l) for l in open(os.path.join(pasta, "resultados.jsonl"))]
for r in linhas:
    for m in ("base", "pm2s"):
        mid = os.path.join(pasta, "saida", r["id"], m + ".mid")
        if "erro" in r.get(m, {}) or not os.path.exists(mid):
            continue
        rend = r[m].get("renderiza")
        r[m] = avaliar.avaliar(os.path.join(pasta, "amostra", r["id"]), mid)
        r[m]["renderiza"] = rend
with open(os.path.join(pasta, "resultados.jsonl"), "w") as f:
    for r in linhas:
        f.write(json.dumps(r, ensure_ascii=False) + "\n")
