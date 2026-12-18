#!/usr/bin/env python3
"""Passo 09: página de conferência do nível para o autor.

Sorteia 5 peças por faixa de 10 níveis (de `dist/niveis.jsonl`), desenha os
primeiros compassos com o Verovio (SVG) e embute o MIDI da peça. O autor ouve,
lê e marca "fácil demais / certo / difícil demais"; as marcas ficam no
navegador (localStorage) e saem em CSV pelo botão "Baixar marcações".

    python3 tool/nivelar/conferencia.py [--semente 1] [--por-faixa 5]
        [--compassos 12] [--saida dist/conferencia/index.html]

O som usa o `html-midi-player` (CDN): precisa de internet ao abrir a página.
Só entram peças de confiança alta, para a conferência medir a regra e não o
palpite; `--com-baixa` inclui as outras.
"""
import argparse
import base64
import csv
import html
import json
import random
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
DIST = RAIZ / "dist"
VEROVIO = Path.home() / "rust_projects/verovio_flutter_bridge/verovio/tools/verovio"
DADOS = Path.home() / "rust_projects/verovio_flutter_bridge/verovio/data"


def ler_bytes(entradas, h, tipo):
    e = entradas.get((h, tipo))
    if not e:
        return None
    with open(DIST / e["shard"], "rb") as f:
        f.seek(int(e["data_offset"]))
        return f.read(int(e["size"]))


def svg_de(mxl, compassos):
    with tempfile.TemporaryDirectory() as d:
        ent = Path(d) / "p.mxl"
        ent.write_bytes(mxl)
        saida = Path(d) / "p.svg"
        r = subprocess.run(
            [str(VEROVIO), "-r", str(DADOS), "-t", "svg",
             "--page-width", "1500", "--scale", "45", "--adjust-page-height",
             "--header", "none", "--footer", "none",
             "--select", json.dumps({"measureRange": f"1-{compassos}"}),
             "-o", str(saida), str(ent)],
            capture_output=True, text=True)
        if r.returncode != 0:
            return None
        return saida.read_text(encoding="utf-8") if saida.exists() else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--semente", type=int, default=1)
    ap.add_argument("--por-faixa", type=int, default=5)
    ap.add_argument("--compassos", type=int, default=12)
    ap.add_argument("--com-baixa", action="store_true")
    ap.add_argument("--saida", default=str(DIST / "conferencia" / "index.html"))
    a = ap.parse_args()

    titulos = {r["hash"]: r for r in csv.DictReader(
        open(DIST / "piano.csv", encoding="utf-8"))}
    entradas = {(r["hash"], r["kind"]): r for r in csv.DictReader(
        open(DIST / "entries.csv", encoding="utf-8"))}
    faixas = {i: [] for i in range(10)}
    for linha in open(DIST / "niveis.jsonl", encoding="utf-8"):
        r = json.loads(linha)
        if not r.get("ok") or r["hash"] not in titulos:
            continue
        if r["confianca"] != "alta" and not a.com_baixa:
            continue
        faixas[(r["nivel"] - 1) // 10].append(r)

    rnd = random.Random(a.semente)
    cartoes = []
    for i in range(10):
        cand = faixas[i][:]
        rnd.shuffle(cand)
        n = 0
        for r in cand:
            if n >= a.por_faixa:
                break
            mxl = ler_bytes(entradas, r["hash"], "mxl")
            mid = ler_bytes(entradas, r["hash"], "mid")
            if not mxl or not mid or len(mid) > 300_000:
                continue
            svg = svg_de(mxl, a.compassos)
            if not svg:
                continue
            t = titulos[r["hash"]]
            cartoes.append((i, r, t, svg, mid))
            n += 1
        print(f"faixa {i*10+1}-{i*10+10}: {n} de {a.por_faixa}"
              f" ({len(faixas[i])} candidatas)", file=sys.stderr)

    partes = []
    for i, r, t, svg, mid in cartoes:
        b64 = base64.b64encode(mid).decode()
        partes.append(f"""
<section class="cartao" data-hash="{r['hash']}" data-nivel="{r['nivel']}">
  <h2>Nível {r['nivel']} <small>faixa {i*10+1}–{i*10+10}</small></h2>
  <p class="titulo">{html.escape(t['title'])} <span>{html.escape(t['composer'])}</span></p>
  <p class="motivo">{html.escape(r['motivo'])} · {t['compassos']} compassos</p>
  <div class="partitura">{svg}</div>
  <midi-player src="data:audio/midi;base64,{b64}" sound-font></midi-player>
  <div class="botoes">
    <button data-v="facil">fácil demais</button>
    <button data-v="certo">certo</button>
    <button data-v="dificil">difícil demais</button>
  </div>
</section>""")
    pagina = f"""<!DOCTYPE html>
<html lang="pt"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Conferência de nível — Partituras Livres</title>
<script src="https://cdn.jsdelivr.net/combine/npm/tone@14.7.58,npm/@magenta/music@1.23.1/es6/core.js,npm/focus-visible@5,npm/html-midi-player@1.5.0"></script>
<style>
body{{font-family:system-ui,sans-serif;max-width:980px;margin:1rem auto;padding:0 1rem;color:#222}}
.cartao{{border:1px solid #ccc;border-radius:8px;padding:.8rem 1rem;margin:1rem 0}}
.cartao h2{{margin:.2rem 0}} small{{font-weight:400;color:#666}}
.titulo{{font-weight:600;margin:.2rem 0}} .titulo span{{font-weight:400;color:#555}}
.motivo{{color:#555;margin:.2rem 0 .6rem}}
.partitura{{overflow-x:auto;background:#fff;border:1px solid #eee}}
.partitura svg{{max-width:100%;height:auto}}
.botoes{{display:flex;gap:.5rem;margin-top:.6rem}}
button{{padding:.5rem 1rem;border:1px solid #888;border-radius:6px;background:#f6f6f6;cursor:pointer;font-size:1rem}}
button.on[data-v=facil]{{background:#bfe3ff}} button.on[data-v=certo]{{background:#c6efc6}} button.on[data-v=dificil]{{background:#ffd0c0}}
.topo{{position:sticky;top:0;background:#fffe;padding:.5rem 0;border-bottom:1px solid #ddd;z-index:2}}
</style></head><body>
<div class="topo"><strong>Conferência do nível</strong> — {len(cartoes)} peças, {a.por_faixa} por faixa de 10 níveis.
Leia, ouça e marque se o nível mostrado está <em>fácil demais</em>, <em>certo</em> ou <em>difícil demais</em>
para a "leitura à primeira vista". <span id="cont"></span>
<button id="baixar">Baixar marcações (CSV)</button></div>
{''.join(partes)}
<script>
const K='conferencia-nivel';
const dados=JSON.parse(localStorage.getItem(K)||'{{}}');
function pinta(){{
  let n=0;
  document.querySelectorAll('.cartao').forEach(c=>{{
    const v=dados[c.dataset.hash];
    if(v)n++;
    c.querySelectorAll('button').forEach(b=>b.classList.toggle('on',b.dataset.v===v));
  }});
  document.getElementById('cont').textContent=n+' de '+document.querySelectorAll('.cartao').length+' marcadas.';
}}
document.querySelectorAll('.cartao button').forEach(b=>b.onclick=()=>{{
  dados[b.closest('.cartao').dataset.hash]=b.dataset.v;
  localStorage.setItem(K,JSON.stringify(dados));pinta();
}});
document.getElementById('baixar').onclick=()=>{{
  const l=['hash,nivel,marcacao'];
  document.querySelectorAll('.cartao').forEach(c=>l.push(
    [c.dataset.hash,c.dataset.nivel,dados[c.dataset.hash]||''].join(',')));
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([l.join('\\n')+'\\n'],{{type:'text/csv'}}));
  a.download='conferencia.csv';a.click();
}};
pinta();
</script></body></html>
"""
    saida = Path(a.saida)
    saida.parent.mkdir(parents=True, exist_ok=True)
    saida.write_text(pagina, encoding="utf-8")
    print(f"{len(cartoes)} peças em {saida} ({saida.stat().st_size/1e6:.1f} MB)")


if __name__ == "__main__":
    main()
