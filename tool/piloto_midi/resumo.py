"""Resumo do piloto: tabela por método. Uso: python resumo.py <pasta-de-dados>"""
import json
import os
import re
import statistics as st
import sys

pasta = sys.argv[1]
rs = [json.loads(l) for l in open(os.path.join(pasta, "resultados.jsonl"))]
niv = {}
for l in open(os.path.join(pasta, "medir", "niveis.jsonl")):
    j = json.loads(l)
    niv[j["hash"]] = j["nivel"] if j.get("ok") else None


def compasso_xml(i, m):
    p = os.path.join(pasta, "saida", i, m + ".musicxml")
    t = open(p, errors="ignore").read()
    a = re.search(r"<beats>(\d+)</beats>\s*<beat-type>(\d+)</beat-type>", t)
    return int(a[1]) * 4 / int(a[2]) if a else None


def boa(x, d_nivel):
    return (x["onset_f1"] >= 0.98 and x["valor_acc"] >= 0.85 and x["compasso_ok"]
            and d_nivel is not None and d_nivel <= 5 and x["renderiza"])


print(f"{len(rs)} peças; gabarito renderiza em {sum(r.get('gab_renderiza', False) for r in rs)}")
for m in ("base", "pm2s"):
    ok = []
    for r in rs:
        x = r.get(m, {})
        if "onset_f1" not in x:
            continue
        i = r["id"]
        x = dict(x)
        cg, cp = compasso_xml(i, "gab"), compasso_xml(i, m)
        x["compasso_ok"] = cg is not None and cp is not None and abs(cg - cp) < 0.01 or (
            cp is not None and x["escala"] and abs(cp * x["escala"] - (cg or 0)) < 0.01)
        ng, nm = niv.get(i + "_gab"), niv.get(f"{i}_{m}")
        d = abs(ng - nm) if ng is not None and nm is not None else None
        x["d_nivel"] = d
        ok.append(x)
    n = len(rs)
    print(f"\n== {m}: converteu {len(ok)}/{n}")
    for k in ("onset_f1", "na_batida", "valor_acc"):
        v = [x[k] for x in ok]
        print(f"  {k:10s} mediana {st.median(v):.3f}  p75 {sorted(v)[3*len(v)//4]:.3f}  máx {max(v):.3f}")
    print("  compasso (fôrma) certo:", sum(x["compasso_ok"] for x in ok), "/", len(ok))
    dn = [x["d_nivel"] for x in ok if x["d_nivel"] is not None]
    print("  diferença de nível: mediana", st.median(dn) if dn else None, "| ≤5 em", sum(1 for d in dn if d <= 5), "/", len(dn))
    print("  renderiza:", sum(x["renderiza"] for x in ok), "/", len(ok))
    print("  PEÇAS BOAS:", sum(1 for x in ok if boa(x, x["d_nivel"])), "de", n)
    print("  onset_f1 >= 0.5:", sum(1 for x in ok if x["onset_f1"] >= 0.5), "| na_batida >= 0.9:", sum(1 for x in ok if x["na_batida"] >= 0.9))
gn = [v for k, v in niv.items() if k.endswith("_gab") and v is not None]
print("\nnível do gabarito (score.mid -> partitura -> MusicXML): mediana", st.median(gn), "| =100 em", sum(1 for v in gn if v == 100), "de", len(gn))
