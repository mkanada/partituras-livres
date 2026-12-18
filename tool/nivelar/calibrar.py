#!/usr/bin/env python3
"""Passo 09: calibra os pesos da carga contra o conjunto de referência.

Réplica em Python da regra de `lib/nivel_piano.dart`, para buscar pesos sem
gerar tudo de novo no Dart. `--validar` confere a réplica contra
`dist/niveis.jsonl` (o resultado do Dart) antes de qualquer busca.

    python3 tool/nivelar/calibrar.py --validar
    python3 tool/nivelar/calibrar.py --buscar [--rodadas 4000] [--semente 1]

O conjunto de referência é `tool/nivelar/referencia/referencia.csv`: o `alvo` é
o nível esperado e `grupo` diz se a peça serve para ajustar (`treino`) ou só
para medir (`teste`). A busca vê só o treino; o teste é medido uma vez.
"""
import argparse
import csv
import json
import math
import random
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
DIST = RAIZ / "dist"
COMP = ["notas_s", "polifonia", "densidade", "abertura", "salto", "acidentes",
        "armadura", "linhas", "ritmos", "independencia", "vozes", "partes"]
LIMITE_RARO = 0.05
LIMITE_FIGURA_RARA = 0.05
DISTANCIA_PISOS = 30
FUSA = 6


# ---------------------------------------------------------------- escada ---
class Escada:
    def __init__(self, j):
        self.recursos = j["recursos"]
        self.figuras = {int(k): v for k, v in j["figuras"].items()}
        self.armaduras = {int(k): v for k, v in j["armaduras"].items()}
        self.formulas = j["formulas"]
        self.abertura = sorted((int(k), v) for k, v in j["abertura"].items())
        self.polifonia = sorted((int(k), v) for k, v in j["polifonia"].items())
        self.pesos = j["pesos"]
        self.j = j

    def rec(self, nome):
        return self.recursos.get(nome, 100)

    def limite(self, tabela, valor):
        for k, v in tabela:
            if valor <= k:
                return v
        return 100

    def figura(self, t):
        if t in self.figuras:
            return self.figuras[t]
        if t <= FUSA:
            return self.rec("thirtySecond")
        viz = [v for k, v in self.figuras.items() if k * 2 >= t and k <= t * 2]
        return max(viz) if viz else 100

    def formula(self, f):
        if f in self.formulas:
            return self.formulas[f]
        try:
            n = int(f.split("/")[0])
        except ValueError:
            return 100
        base = {1: "2/4", 2: "2/4", 3: "3/4", 4: "4/4", 8: "4/4", 6: "6/8",
                9: "6/8", 12: "12/8", 5: "12/8", 7: "12/8", 10: "12/8",
                11: "12/8"}.get(n)
        return self.formulas.get(base, 100) if base else 100

    def armadura(self, a):
        return self.armaduras.get(a, 100)


def tiques(chave):
    import re
    m = re.match(r"^(\d+)(\.{0,2})$", chave)
    if not m or int(m.group(1)) == 0:
        return None
    dur = int(m.group(1))
    if 192 % dur:
        return None
    pontos = len(m.group(2))
    return (192 // dur) * ((1 << (pontos + 1)) - 1) // (1 << pontos)


def p75(xs):
    s = sorted(xs)
    return s[max(0, math.ceil(0.75 * len(s)) - 1)]


SALTO = ["salto"]  # o componente que vale como salto (passo 09)
MEDIDAS = [DIST / "medidas.jsonl"]


def pontos(c, w, escrito=True):
    t = {
        "notas_s": c["notas_s"] * w["notas_s"],
        "polifonia": c["polifonia"] * w["polifonia"],
        "densidade": max(0.0, c["densidade"] - 2.5) * w["densidade"],
        "abertura": c["abertura"] * w["abertura"],
        "salto": c[SALTO[0]] * w["salto"],
        "acidentes": c["acidentes"] * w["acidentes"],
        "armadura": c["armadura"] * w["armadura"],
        "linhas": c["linhas"] * w["linhas"],
        "ritmos": c["ritmos"] * w["ritmos"],
        "independencia": c["independencia"] * w["independencia"],
        "vozes": max(0.0, c["vozes"] - 1) * w["vozes"],
        "partes": max(0.0, c["partes"] - 2) * w["partes"],
    }
    if not escrito:
        t["notas_s"] = 0.0
        t["salto"] = 0.0
    return sum(t.values())


# ---------------------------------------------------------------- curva ----
def carregar_exercicios(caminho):
    por_nivel = {}
    for linha in open(caminho, encoding="utf-8"):
        r = json.loads(linha)
        por_nivel.setdefault(r["n"], []).append(r["c"])
    return por_nivel


def curva(exercicios, w, pct):
    saida, acc = [], 0.0
    for n in range(1, 101):
        ps = sorted(pontos(c, w) for c in exercicios[n])
        v = ps[min(len(ps) - 1, max(0, math.ceil(pct * len(ps)) - 1))]
        acc = max(acc, v)
        saida.append(acc)
    return saida


def piso_carga(cv, p):
    # menor nível cuja pontuação chega a p (a curva é crescente)
    lo, hi = 0, 99
    if cv[99] < p:
        return 100
    while lo < hi:
        meio = (lo + hi) // 2
        if cv[meio] >= p:
            hi = meio
        else:
            lo = meio + 1
    return lo + 1


# ---------------------------------------------------------------- peças ----
class Peca:
    """O que não depende dos pesos fica calculado uma vez."""

    def __init__(self, m, esc):
        self.hash = m["hash"]
        self.escrito = m["andamento"] == "escrito"
        n = m["compassos"]
        contaveis = {k: v for k, v in m["recursos"].items()
                     if len(set(v)) / n >= LIMITE_RARO}
        const = [esc.armadura(abs(m["armadura"]))]
        const += [esc.formula(f) for f in m["formulas"]]
        for k, c in m["figuras"].items():
            t = tiques(k)
            if t is not None and c / m["notas"] >= LIMITE_FIGURA_RARA:
                const.append(esc.figura(t))
        self.constantes = max([1] + const)
        self.janelas = []
        for j in m["janelas"]:
            rec = 1
            for nome, cs in contaveis.items():
                if any(j["de"] <= x <= j["ate"] for x in cs):
                    rec = max(rec, esc.rec(nome))
            c = j["componentes"]
            self.janelas.append({
                "rec": rec,
                "ab": esc.limite(esc.abertura, round(c["abertura"])),
                "pol": esc.limite(esc.polifonia, round(c["polifonia"])),
                "c": c,
            })

    def nivel(self, w, cv, usar_ab=True, usar_pol=True):
        recs, cargas, niveis = [], [], []
        for j in self.janelas:
            carga = piso_carga(cv, pontos(j["c"], w, self.escrito))
            lim = max(j["ab"] if usar_ab else 1, j["pol"] if usar_pol else 1)
            recs.append(j["rec"])
            cargas.append(carga)
            niveis.append(max(j["rec"], carga, lim))
        nivel = max(p75(niveis), self.constantes)
        pr, pc = max(p75(recs), self.constantes), p75(cargas)
        baixa = (not self.escrito) or abs(pr - pc) > DISTANCIA_PISOS
        return nivel, baixa


def carregar_medidas(hashes=None):
    out = {}
    for linha in open(MEDIDAS[0], encoding="utf-8"):
        m = json.loads(linha)
        if m.get("ok") and (hashes is None or m["hash"] in hashes):
            out[m["hash"]] = m
    return out


# ------------------------------------------------------------- métricas ----
def rank(xs):
    ordem = sorted(range(len(xs)), key=lambda i: xs[i])
    r = [0.0] * len(xs)
    i = 0
    while i < len(ordem):
        j = i
        while j + 1 < len(ordem) and xs[ordem[j + 1]] == xs[ordem[i]]:
            j += 1
        for k in range(i, j + 1):
            r[ordem[k]] = (i + j) / 2 + 1
        i = j + 1
    return r


def spearman(a, b):
    ra, rb = rank(a), rank(b)
    n = len(a)
    ma, mb = sum(ra) / n, sum(rb) / n
    num = sum((x - ma) * (y - mb) for x, y in zip(ra, rb))
    da = math.sqrt(sum((x - ma) ** 2 for x in ra))
    db = math.sqrt(sum((y - mb) ** 2 for y in rb))
    return num / (da * db) if da and db else 0.0


def fase(n):
    return (n - 1) // 20 + 1


def metricas(pecas, alvos, w, cv, **opc):
    obt = [p.nivel(w, cv, **opc)[0] for p in pecas]
    mae = sum(abs(a - b) for a, b in zip(obt, alvos)) / len(alvos)
    certos = sum(1 for a, b in zip(obt, alvos)
                 if fase(a) == fase(b) or abs(a - b) <= 10)
    a20 = sum(1 for a, b in zip(obt, alvos) if abs(a - b) <= 20)
    facil = sum(1 for a, b in zip(obt, alvos) if a < b - 20)
    return {"spearman": spearman(obt, alvos), "mae": mae,
            "fase_ou_10": certos / len(alvos),
            # critério D16: a_20 >= 2/3 e rotulada_facil <= 5%
            "a_20": a20 / len(alvos), "rotulada_facil": facil / len(alvos),
            "n": len(alvos)}, obt


# ----------------------------------------------------------------- main ----
def validar(esc):
    medidas = carregar_medidas()
    ex = carregar_exercicios(DIST / "nivelar" / "exercicios.jsonl")
    pct = esc.j["versao"].get("percentil_carga", 0.9)
    lim = esc.j.get("limites", {})
    ab, pol = lim.get("abertura", True), lim.get("polifonia", True)
    SALTO[0] = esc.j.get("salto", "salto")
    cv = curva(ex, esc.pesos, pct)
    dart = {}
    for linha in open(DIST / "niveis.jsonl", encoding="utf-8"):
        r = json.loads(linha)
        if r.get("ok"):
            dart[r["hash"]] = r
    difer = []
    for h, m in medidas.items():
        n, baixa = Peca(m, esc).nivel(esc.pesos, cv, usar_ab=ab, usar_pol=pol)
        d = dart[h]
        if n != d["nivel"] or baixa != (d["confianca"] == "baixa"):
            difer.append((h, n, d["nivel"]))
    print(f"réplica: {len(medidas) - len(difer)} de {len(medidas)} iguais ao Dart")
    for x in difer[:8]:
        print("  diferença:", x)
    return not difer


def criterio(esc):
    """Critério do passo 09 (D16) com a escada e os pesos em uso, nas duas metades."""
    SALTO[0] = esc.j.get("salto", "salto")
    ex = carregar_exercicios(DIST / "nivelar" / "exercicios.jsonl")
    cv = curva(ex, esc.pesos, esc.j["versao"].get("percentil_carga", 0.9))
    lim = esc.j.get("limites", {})
    ref = ler_referencia()
    medidas = carregar_medidas({r["hash"] for r in ref})
    ok = True
    for g in ("teste", "treino"):
        rs = [r for r in ref if r["grupo"] == g and r["hash"] in medidas]
        m, _ = metricas([Peca(medidas[r["hash"]], esc) for r in rs],
                        [float(r["alvo"]) for r in rs], esc.pesos, cv,
                        usar_ab=lim.get("abertura", True),
                        usar_pol=lim.get("polifonia", True))
        passa = m["a_20"] >= 2 / 3 and m["rotulada_facil"] <= 0.05
        ok = ok and passa if g == "teste" else ok
        print(f"{g:6} n={m['n']}: a até 20 níveis {m['a_20']:.1%} (mín. 66,7%); "
              f"rotulada mais fácil por mais de 20 {m['rotulada_facil']:.1%} "
              f"(máx. 5%); correlação {m['spearman']:.3f} -> "
              f"{'passa' if passa else 'NÃO passa'}")
    return ok


def ler_referencia():
    linhas = list(csv.DictReader(open(
        RAIZ / "tool/nivelar/referencia/referencia.csv", encoding="utf-8")))
    return linhas


def buscar(esc, rodadas, semente, trocar=False, reg=0.0, limite=None):
    rnd = random.Random(semente)
    ref = ler_referencia()
    medidas = carregar_medidas({r["hash"] for r in ref})
    ref = [r for r in ref if r["hash"] in medidas]
    ex = carregar_exercicios(DIST / "nivelar" / "exercicios.jsonl")
    pecas = {r["hash"]: Peca(medidas[r["hash"]], esc) for r in ref}
    g_tr, g_te = ("teste", "treino") if trocar else ("treino", "teste")
    treino = [r for r in ref if r["grupo"] == g_tr]
    teste = [r for r in ref if r["grupo"] == g_te]
    pt = [pecas[r["hash"]] for r in treino]
    at = [float(r["alvo"]) for r in treino]
    ps = [pecas[r["hash"]] for r in teste]
    as_ = [float(r["alvo"]) for r in teste]
    base = dict(esc.pesos)
    amostra = next(iter(medidas.values()))["janelas"][0]["componentes"]
    saltos = [k for k in ("salto", "salto_p90", "salto_p75", "salto_p50")
              if k in amostra]
    if len(saltos) < 2:
        saltos = []

    def avaliar(w, pct, ab, pol, sk="salto"):
        SALTO[0] = sk
        cv = curva(ex, w, pct)
        m, _ = metricas(pt, at, w, cv, usar_ab=ab, usar_pol=pol)
        pen = reg * sum(abs(math.log(max(f, 0.05))) for f in w_f(w))
        return m["mae"] - 20 * m["spearman"] + pen, m

    def w_f(w):
        return [w[k] / base[k] for k in COMP]

    SALTO[0] = "salto"
    cv0 = curva(ex, base, 0.9)
    antes_t, _ = metricas(pt, at, base, cv0)
    antes_s, _ = metricas(ps, as_, base, cv0)
    print(f"ANTES treino {antes_t}\nANTES teste  {antes_s}")

    melhor = (None, None)
    # estado: fatores multiplicativos por componente + opções
    atual = {"f": {k: 1.0 for k in COMP}, "pct": 0.9, "ab": True, "pol": True,
             "sk": "salto"}
    def pesos_de(e):
        return {k: base[k] * e["f"][k] for k in COMP}
    perda, _ = avaliar(pesos_de(atual), atual["pct"], atual["ab"], atual["pol"], atual["sk"])
    melhor = (perda, json.loads(json.dumps(atual)))
    for i in range(rodadas):
        cand = json.loads(json.dumps(melhor[1]))
        for _ in range(rnd.choice([1, 1, 2, 3])):
            k = rnd.choice(COMP + ["pct", "ab", "pol"] + (["sk"] if saltos else []))
            if k == "sk":
                cand["sk"] = rnd.choice(saltos)
            elif k == "pct":
                cand["pct"] = rnd.choice([0.5, 0.75, 0.9])
            elif k == "ab":
                cand["ab"] = not cand["ab"]
            elif k == "pol":
                cand["pol"] = not cand["pol"]
            else:
                cand["f"][k] = max(0.0, cand["f"][k] * rnd.choice(
                    [0.0, 0.25, 0.5, 0.7, 1.4, 2.0, 3.0]) if cand["f"][k] > 0
                    else rnd.choice([0.25, 0.5, 1.0]))
        if limite and any(not (1 / limite <= f <= limite) for f in cand["f"].values()):
            continue
        p, _ = avaliar(pesos_de(cand), cand["pct"], cand["ab"], cand["pol"], cand["sk"])
        if p < melhor[0]:
            melhor = (p, cand)
    est = melhor[1]
    w = pesos_de(est)
    SALTO[0] = est["sk"]
    cv = curva(ex, w, est["pct"])
    mt, _ = metricas(pt, at, w, cv, usar_ab=est["ab"], usar_pol=est["pol"])
    ms, obt = metricas(ps, as_, w, cv, usar_ab=est["ab"], usar_pol=est["pol"])
    print(f"DEPOIS treino {mt}\nDEPOIS teste  {ms}")
    print("fatores:", {k: round(v, 3) for k, v in est["f"].items()})
    print("salto:", est["sk"], "| percentil da curva:", est["pct"], "| limite de abertura:", est["ab"],
          "| limite de polifonia:", est["pol"])
    saida = {"pesos": {k: round(v, 4) for k, v in w.items()},
             "salto": est["sk"],
             "percentil_carga": est["pct"], "limite_abertura": est["ab"],
             "limite_polifonia": est["pol"]}
    (DIST / "nivelar" / "pesos-calibrados.json").write_text(
        json.dumps(saida, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return saida


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--validar", action="store_true")
    ap.add_argument("--buscar", action="store_true")
    ap.add_argument("--criterio", action="store_true",
                    help="mede o critério do passo 09 (D16) na escada em uso")
    ap.add_argument("--rodadas", type=int, default=3000)
    ap.add_argument("--semente", type=int, default=1)
    ap.add_argument("--escada", default=str(DIST / "nivelar" / "escada.json"),
                    help="a busca parte dos pesos do zywny: gere esta escada com "
                         "`gerar_escada --pesos zywny`; a validação usa a calibrada")
    ap.add_argument("--medidas", default=str(DIST / "medidas.jsonl"))
    ap.add_argument("--trocar", action="store_true",
                    help="treina na metade de teste e mede na de treino")
    ap.add_argument("--reg", type=float, default=0.0,
                    help="penalidade por log-fator (contra sobreajuste)")
    ap.add_argument("--limite", type=float, default=None,
                    help="cada fator fica entre 1/L e L")
    a = ap.parse_args()
    MEDIDAS[0] = Path(a.medidas)
    esc = Escada(json.load(open(a.escada, encoding="utf-8")))
    if a.validar:
        sys.exit(0 if validar(esc) else 1)
    if a.criterio:
        sys.exit(0 if criterio(esc) else 1)
    if a.buscar:
        buscar(esc, a.rodadas, a.semente, a.trocar, a.reg, a.limite)


if __name__ == "__main__":
    main()
