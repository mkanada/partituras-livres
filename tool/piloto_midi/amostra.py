"""Escolhe e baixa a amostra do piloto (passo 21) do PianoCoRe-A.

Uso: python -I amostra.py <pasta-de-dados> [total=60]
Lê <pasta>/pianocore/metadata.csv; grava <pasta>/amostra/<id>/{perf.mid,score.mid,align.npz}
e <pasta>/amostra.csv. Seed fixa: a mesma amostra sempre.
"""
import os
import sys

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import zip_http  # noqa: E402

URL = "https://zenodo.org/records/19186016/files/PianoCoRe-1.0-refined.zip?download=1"
PREFIXO = "PianoCoRe/refined/"


def escolher(meta, total=60, por_compositor=3, seed=21):
    r = meta[
        (meta.is_refined == True)  # noqa: E712
        & (meta.is_duplicate == False)  # noqa: E712
        & (meta.quality_label == "high quality")
        & (meta.performance_dataset != "Aria-MIDI")
        & meta.refined_score_note_count.between(250, 1500)
    ]
    # uma execução por obra
    r = r.sample(frac=1, random_state=seed).drop_duplicates(
        ["composer", "composition", "movement"]
    )
    # no máximo N por compositor, compositores mais variados primeiro
    r = r.groupby("composer", group_keys=False).head(por_compositor)
    r = r.sample(frac=1, random_state=seed)
    # uma de cada compositor por rodada, até chegar ao total
    r["rank"] = r.groupby("composer").cumcount()
    r = r.sort_values(["rank"], kind="stable").head(total)
    return r.reset_index(drop=True)


def main():
    pasta = sys.argv[1]
    total = int(sys.argv[2]) if len(sys.argv) > 2 else 60
    meta = pd.read_csv(os.path.join(pasta, "pianocore", "metadata.csv"), low_memory=False)
    a = escolher(meta, total)
    z = zip_http.abrir(URL)
    nomes = set(z.namelist())
    ok = []
    for _, l in a.iterrows():
        d = os.path.join(pasta, "amostra", l.id)
        os.makedirs(d, exist_ok=True)
        pares = [
            ("perf.mid", l.refined_performance_midi_path),
            ("score.mid", l.refined_score_midi_path),
            ("align.npz", l.refined_alignment_path),
        ]
        try:
            for dest, rel in pares:
                n = PREFIXO + rel
                if n not in nomes:
                    raise KeyError(n)
                with open(os.path.join(d, dest), "wb") as f:
                    f.write(z.read(n))
            ok.append(l.id)
        except Exception as e:  # noqa: BLE001
            print("falhou", l.id, e)
    a[a.id.isin(ok)].to_csv(os.path.join(pasta, "amostra.csv"), index=False)
    print(len(ok), "peças;", a[a.id.isin(ok)].composer.nunique(), "compositores")


if __name__ == "__main__":
    main()
