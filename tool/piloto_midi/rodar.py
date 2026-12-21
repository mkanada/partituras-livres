"""Roda o piloto: converte cada peça da amostra por 2 métodos e mede.

Uso: python rodar.py <pasta-de-dados>
Grava <pasta>/saida/<id>/{base,pm2s,gab}.{mid,musicxml} e <pasta>/resultados.jsonl
(retomável: peças já gravadas são puladas).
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
import pandas as pd  # noqa: E402
import verovio  # noqa: E402


def renderiza(xml):
    try:
        tk = verovio.toolkit()
        tk.setOptions({"pageWidth": 1200, "pageHeight": 2000, "scale": 40})
        if not tk.loadFile(xml):
            return False
        return tk.getPageCount() > 0 and len(tk.renderToSVG(1)) > 1000
    except Exception:  # noqa: BLE001
        return False


def main():
    pasta = sys.argv[1]
    meta = pd.read_csv(os.path.join(pasta, "amostra.csv"))
    res_path = os.path.join(pasta, "resultados.jsonl")
    feitos = set()
    if os.path.exists(res_path):
        feitos = {json.loads(l)["id"] for l in open(res_path)}
    for _, l in meta.iterrows():
        if l.id in feitos:
            continue
        d = os.path.join(pasta, "amostra", l.id)
        out = os.path.join(pasta, "saida", l.id)
        os.makedirs(out, exist_ok=True)
        r = {"id": l.id, "composer": l.composer, "composition": l.composition,
             "movement": None if pd.isna(l.movement) else l.movement}
        t0 = time.time()
        try:
            converter.mid_para_musicxml(os.path.join(d, "score.mid"), os.path.join(out, "gab.musicxml"))
            r["gab_renderiza"] = renderiza(os.path.join(out, "gab.musicxml"))
        except Exception as e:  # noqa: BLE001
            r["gab_erro"] = repr(e)[:200]
        for m in ("base", "pm2s"):
            try:
                if m == "base":
                    converter.base_grade(os.path.join(d, "perf.mid"), os.path.join(out, "base.mid"))
                else:
                    converter.pm2s(os.path.join(d, "perf.mid"), os.path.join(out, "pm2s.mid"))
                converter.mid_para_musicxml(os.path.join(out, m + ".mid"), os.path.join(out, m + ".musicxml"))
                r[m] = avaliar.avaliar(d, os.path.join(out, m + ".mid"))
                r[m]["renderiza"] = renderiza(os.path.join(out, m + ".musicxml"))
            except Exception as e:  # noqa: BLE001
                r[m] = {"erro": repr(e)[:300]}
        r["segundos"] = round(time.time() - t0, 1)
        with open(res_path, "a") as f:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
        print(l.id, r.get("pm2s", {}).get("onset_f1"), r["segundos"], flush=True)


if __name__ == "__main__":
    main()
