#!/usr/bin/env python3
"""Passo 19: baixa as peças de piano do Mutopia (LilyPond) e converte para MXL + MIDI.

Uso (três etapas; cada uma retoma de onde parou):

    python3 tool/mutopia.py lista                       # catálogo do site -> lista.json (teclado solo)
    python3 tool/mutopia.py baixar --limite 10          # fontes .ly (e .ily) das escolhidas
    python3 tool/mutopia.py converter --limite 10 -j 2  # converte, confere com o MIDI, empacota

Opções comuns:
    --trabalho DIR   rascunho: lista.json, fontes/, res/ (padrão: ~/dados/mutopia)
    --ly2mxml DIR    onde está o conversor (padrão: ../ly2mxml, com .venv e ferramentas/lilypond)
    --licenca TXT    só licenças que contenham o texto (padrão: "Public Domain"; repetível;
                     "tudo" não filtra). As CC BY e BY-SA pedem crédito na ficha (passo 19, tarefa 3).
    --ids N [N...]   só estes números do Mutopia
    --limite N       só as N primeiras (por número) que passam nos filtros

Cada MusicXML sai com a licença e a origem em `<identification>` (`rights`, `encoder`, `source`,
`relation`, `miscellaneous-field`) e num comentário no começo; ver `conversor/identificacao.py`.

`converter` grava, em dist/ (fora do git):
    mutopia/mutopia-<id>[-<n>].mxl  e  .mid   só das partituras que batem inteiras com o MIDI
    mutopia/_resultado.csv                    uma linha por partitura tentada (para medir a taxa)
    mutopia.csv                               só as que entraram (metadados e licença)

Só entra a partitura cujas notas todas batem com o MIDI do próprio LilyPond. O MIDI publicado é
esse MIDI. Peça com vários `.ly` principais, ou vários `\\score`, vira `-1`, `-2`...

Um método (`tool/metodos.py`) é um livro de muitas peças: vira uma obra por peça, na ordem do
livro (`-1`, `-2`...), com o título, o compositor e a lição do CSV dele.

Um `.ly` é código: o LilyPond executa o Scheme que vier nele. A conversão roda sempre dentro do
`bwrap` (sem rede, disco só de leitura, fora a pasta de saída e uma pasta temporária própria). Sem `bwrap` o script
se recusa a converter, salvo com --sem-isolamento (só para depurar, e nunca com fonte de fora).

Só a biblioteca padrão. O conversor é o `ly2mxml` (MIT), que fica fora deste repositório.
"""

from __future__ import annotations

import argparse
import csv
import html
import io
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path, PurePosixPath

sys.path.insert(0, str(Path(__file__).resolve().parent))
import metodos  # noqa: E402

RAIZ = Path(__file__).resolve().parent.parent
SITE = "https://www.mutopiaproject.org"
TABELA = SITE + "/cgibin/make-table.cgi?startat={}&Instrument={}"
AGENTE = "partituras-livres-tool/1"
# Teclado solo. O Mutopia tem uma listagem por instrumento, e o que é só para cravo ou
# clavicórdio não aparece na de piano.
LISTAGENS = ("Piano", "Pianoforte", "Harpsichord", "Clavichord", "Keyboard")
TECLADOS = {"piano", "pianoforte", "harpsichord", "clavichord", "keyboard"}
ORGAOS = {"organ", "orgue"}  # valem junto de um dos de cima, não sozinhos
MAX_ARQUIVO = 5_000_000  # um .ly maior que isto não é partitura de piano solo
TIMEOUT_PECA = 300
COLUNAS = ["id", "mutopia_id", "titulo", "compositor", "opus", "instrumento", "licenca",
           "arranjador", "fonte", "url", "status", "notas", "avisos", "mxl_bytes", "mid_bytes",
           "metodo", "licao", "posicao"]  # as três últimas, só nas peças de método
CONTAINER = (
    '<?xml version="1.0" encoding="UTF-8"?>\n<container version="1.0"><rootfiles>'
    '<rootfile full-path="{}" media-type="application/vnd.recordare.musicxml+xml"/>'
    "</rootfiles></container>\n"
)


# --- lista -------------------------------------------------------------------------------

def abrir(url: str, tentativas: int = 3) -> bytes:
    ultimo = None
    for n in range(tentativas):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": AGENTE})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:  # rede instável não derruba a etapa
            ultimo = e
            time.sleep(2 * (n + 1))
    raise RuntimeError(f"falhou {url}: {ultimo}")


def ler_pagina(texto: str) -> list[dict]:
    """Peças de uma página de `make-table.cgi`."""
    pecas = []
    for bloco in re.split(r'<table class="table-bordered result-table">', texto)[1:]:
        i = re.search(r"piece-info\.cgi\?id=(\d+)", bloco)
        if not i:
            continue
        c = [html.unescape(re.sub(r"<[^>]+>", "", x)).strip()
             for x in re.findall(r"<td>(.*?)</td>", bloco, re.S)]
        if len(c) < 12:
            continue
        links = [html.unescape(x) for x in re.findall(r'href="([^"]+)"', bloco)]
        pecas.append({
            "id": i[1], "titulo": c[0], "compositor": c[1], "opus": c[2], "instrumento": c[4],
            "data": c[5], "estilo": c[6], "arranjador": c[7], "fonte": c[8], "licenca": c[9],
            "atualizada": c[11],
            "links": [u for u in links if "/ftp/" in u and u.endswith((".ly", ".zip", "/"))],
        })
    return pecas


def teclado_solo(rotulo: str) -> bool:
    """O filtro por instrumento do site traz também voz+piano, duetos etc. Vale o rótulo que
    só tem instrumentos de teclado, escritos de qualquer jeito ("Harpsichord,Clavichord",
    "Piano/Harpsichord")."""
    partes = {x.strip().lower() for x in re.split(r"[,/]", rotulo.removeprefix("for "))} - {""}
    return partes <= TECLADOS | ORGAOS and bool(partes & TECLADOS)


def ler_listagem(instrumento: str) -> dict[str, dict]:
    """Todas as páginas da listagem de um instrumento, por número da peça."""
    pecas, inicio = {}, 0
    while True:
        novas = 0
        url = TABELA.format(inicio, instrumento)
        for p in ler_pagina(abrir(url).decode("utf-8", "replace")):
            novas += p["id"] not in pecas
            pecas[p["id"]] = p
        if not novas:
            return pecas
        inicio += 10
        time.sleep(0.3)


def etapa_lista(args) -> int:
    pecas = {}
    for instrumento in LISTAGENS:
        pecas.update(ler_listagem(instrumento))
    if not pecas:
        print("erro: nenhuma peça lida; o formato do site mudou?", file=sys.stderr)
        return 1
    args.trabalho.mkdir(parents=True, exist_ok=True)
    # um método entra mesmo com o instrumento escrito de outro jeito ("Piano, Pianoforte, ...")
    solo = [p for p in pecas.values()
            if teclado_solo(p["instrumento"]) or p["id"] in metodos.METODOS]
    (args.trabalho / "lista.json").write_text(
        json.dumps(sorted(solo, key=lambda p: int(p["id"])), ensure_ascii=False, indent=0),
        encoding="utf-8")
    print(f"{len(pecas)} peças de teclado no site; {len(solo)} de teclado solo em lista.json")
    return 0


def escolher(args) -> list[dict]:
    """As peças da lista que passam nos filtros, por número."""
    arq = args.trabalho / "lista.json"
    if not arq.exists():
        sys.exit(f"sem {arq}: rode `lista` primeiro")
    pecas = json.loads(arq.read_text(encoding="utf-8"))
    if args.ids:
        pecas = [p for p in pecas if p["id"] in set(args.ids)]
    licencas = args.licenca or ["Public Domain"]
    if "tudo" not in licencas:
        pecas = [p for p in pecas if any(t in p["licenca"] for t in licencas)]
    pecas.sort(key=lambda p: int(p["id"]))
    return pecas[: args.limite] if args.limite else pecas


# --- fontes ------------------------------------------------------------------------------

def extrair_zip(dados: bytes, destino: Path) -> int:
    """Extrai só `.ly`/`.ily` de um ZIP, sem sair de `destino` nem aceitar arquivo enorme."""
    n = 0
    raiz = destino.resolve()
    with zipfile.ZipFile(io.BytesIO(dados)) as z:
        for info in z.infolist():
            if info.is_dir() or not info.filename.lower().endswith((".ly", ".ily")):
                continue
            alvo = (destino / info.filename).resolve()
            if not alvo.is_relative_to(raiz) or info.file_size > MAX_ARQUIVO:
                continue
            alvo.parent.mkdir(parents=True, exist_ok=True)
            alvo.write_bytes(z.read(info))
            n += 1
    return n


def baixar_uma(trabalho: Path, p: dict) -> str:
    pasta = trabalho / "fontes" / p["id"]
    if pasta.exists():
        return "ja"
    ly = [u for u in p["links"] if u.endswith(".ly")]
    zips = [u for u in p["links"] if u.endswith(".zip") and "ly" in u.rsplit("/", 1)[-1].lower()]
    if not ly and not zips:
        return "sem fonte"
    url = urllib.parse.quote((ly or zips)[0], safe=":/%")
    try:
        dados = abrir(url)
    except RuntimeError as e:
        return f"erro: {e}"
    parcial = pasta.with_name(pasta.name + ".parcial")
    shutil.rmtree(parcial, ignore_errors=True)
    parcial.mkdir(parents=True)
    if ly:
        if len(dados) > MAX_ARQUIVO:
            return "grande demais"
        (parcial / PurePosixPath(ly[0]).name).write_bytes(dados)
    elif not extrair_zip(dados, parcial):
        shutil.rmtree(parcial)
        return "zip sem .ly"
    parcial.rename(pasta)  # só existe `fontes/<id>` se o download terminou
    time.sleep(0.2)
    return "ly" if ly else "zip"


def etapa_baixar(args) -> int:
    pecas = escolher(args)
    (args.trabalho / "fontes").mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(3) as ex:
        res = list(ex.map(lambda p: baixar_uma(args.trabalho, p), pecas))
    for r in sorted(set(res)):
        print(f"{res.count(r):5d}  {r}")
    return 0 if all(r in ("ja", "ly", "zip") for r in res) else 1


# --- conversão ---------------------------------------------------------------------------

def principais(pasta: Path) -> list[Path]:
    """Os `.ly` que ninguém inclui (os outros são pedaços: `\\include "hub.ly"`)."""
    arquivos = sorted(pasta.rglob("*.ly"))
    incluidos = set()
    for a in arquivos:
        for nome in re.findall(r'\\include\s+"([^"]+)"', a.read_text("utf-8", "replace")):
            incluidos.add(PurePosixPath(nome).name)
    mains = [a for a in arquivos if a.name not in incluidos]
    return mains or arquivos


def empacotar_mxl(musicxml: Path, destino: Path) -> None:
    """O app troca a partitura salva quando o CRC do MXL muda, então o mesmo MusicXML não pode
    gerar outros bytes: a data dentro do ZIP é fixa, e um MXL que já tem este conteúdo fica."""
    nome = musicxml.name
    partes = {"META-INF/container.xml": CONTAINER.format(nome).encode(), nome: musicxml.read_bytes()}
    if destino.exists():
        try:
            with zipfile.ZipFile(destino) as z:
                if {n: z.read(n) for n in z.namelist()} == partes:
                    return
        except zipfile.BadZipFile:
            pass  # sobra de uma execução interrompida: grava de novo
    with zipfile.ZipFile(destino, "w") as z:
        for n, dados in partes.items():
            z.writestr(zipfile.ZipInfo(n, (1980, 1, 1, 0, 0, 0)), dados,
                       compress_type=zipfile.ZIP_DEFLATED)


def comando_isolado(saida: Path, tmp: Path, sem_isolamento: bool) -> list[str]:
    if sem_isolamento:
        return []
    # A pasta temporária é montada no próprio caminho e vira TMPDIR; não se monta por cima de
    # /tmp, senão a fonte que estiver lá (ex.: o trabalho num teste) some dentro do bwrap.
    return ["bwrap", "--ro-bind", "/", "/", "--dev", "/dev", "--proc", "/proc",
            "--bind", str(tmp), str(tmp), "--setenv", "TMPDIR", str(tmp),
            "--bind", str(saida), str(saida),
            "--unshare-net", "--unshare-pid", "--die-with-parent",
            "--setenv", "PYTHONDONTWRITEBYTECODE", "1", "--chdir", str(saida)]


def metadados_de(p: dict) -> dict:
    """Licença e origem que o site sabe e o `\\header` do `.ly` nem sempre diz. O conversor os
    põe em `<identification>` do MusicXML (`conversor/identificacao.py` do ly2mxml)."""
    return {"colecao": "Mutopia Project", "colecao_id": p["id"], "licenca": p["licenca"],
            "url": f"{SITE}/cgibin/piece-info.cgi?id={p['id']}"}


def converter_fonte(args, ly: Path, saida: Path, metadados: dict | None = None) -> dict:
    """Roda o `converter-uma.py` do ly2mxml sobre um `.ly` e devolve o `resultado.json`."""
    shutil.rmtree(saida, ignore_errors=True)
    saida.mkdir(parents=True)
    extra = []
    if metadados:
        arq = saida.parent / f"{saida.name}.metadados.json"   # fora de `saida`, que o bwrap escreve
        arq.write_text(json.dumps(metadados, ensure_ascii=False), encoding="utf-8")
        extra = ["--metadados", str(arq)]
    py = args.ly2mxml / ".venv" / "bin" / "python"
    worker = args.ly2mxml / "scripts" / "converter-uma.py"
    with tempfile.TemporaryDirectory() as tmp:
        cmd = comando_isolado(saida, Path(tmp), args.sem_isolamento) + [
            str(py), "-I", str(worker), str(ly), str(saida)] + extra
        try:
            r = subprocess.run(cmd, capture_output=True, text=True, errors="replace",
                               timeout=TIMEOUT_PECA)
        except subprocess.TimeoutExpired:
            return {"status": "ERRO-tempo", "erro": f"mais de {TIMEOUT_PECA} s", "partituras": []}
    arq = saida / "resultado.json"
    if not arq.exists():
        erro = (r.stderr.strip().splitlines() or ["sem mensagem"])[-1][:200]
        return {"status": "ERRO", "erro": erro, "partituras": []}
    return json.loads(arq.read_text(encoding="utf-8"))


def linha_base(p: dict, ident: str) -> dict:
    return {"id": ident, "mutopia_id": p["id"], "titulo": p["titulo"],
            "compositor": p["compositor"], "opus": p["opus"], "instrumento": p["instrumento"],
            "licenca": p["licenca"], "arranjador": p["arranjador"], "fonte": p["fonte"],
            "url": f"{SITE}/cgibin/piece-info.cgi?id={p['id']}", "mxl_bytes": "", "mid_bytes": ""}


def registrar(lin: dict, x: dict, pasta: Path, dist: Path, aceita: bool = False) -> dict:
    """Completa a linha com uma partitura do resultado; se ela entra, grava o MXL e o MIDI."""
    lin["notas"] = f"{x['notas_ok']}/{x['notas']}" if x["notas"] is not None else ""
    lin["avisos"] = len([a for a in x["avisos"] if not a.startswith("versão original")])
    if (x["ok"] or aceita) and x["midi"]:
        mxl, mid = dist / f"{lin['id']}.mxl", dist / f"{lin['id']}.mid"
        empacotar_mxl(pasta / x["musicxml"], mxl)
        shutil.copyfile(pasta / x["midi"], mid)
        lin.update(status="ok", mxl_bytes=mxl.stat().st_size, mid_bytes=mid.stat().st_size)
    else:
        lin["status"] = "midi-difere" if x["ok"] is False else "sem-midi"
    return lin


def converter_metodo(args, p: dict, metodo: metodos.Metodo, dist: Path) -> list[dict]:
    """Um livro de muitas peças: uma linha por peça, na ordem do livro. De cada peça vale só a
    primeira partitura (as outras são tabelas de ornamentos, sem MIDI)."""
    montadas = args.trabalho / "res" / f"{p['id']}-fontes"
    shutil.rmtree(montadas, ignore_errors=True)
    linhas = []
    for ly, info in metodos.montar(metodo, args.trabalho / "fontes" / p["id"], montadas):
        ident = f"mutopia-{p['id']}-{info['posicao']}"
        saida = args.trabalho / "res" / ident
        res = converter_fonte(args, ly, saida, metadados_de(p))
        lin = linha_base(p, ident)
        lin.update(titulo=info["titulo"], compositor=info["compositor"], opus="",
                   metodo=info["metodo"], licao=info["licao"], posicao=info["posicao"])
        if res["partituras"]:
            registrar(lin, res["partituras"][0], saida, dist, info["peca"] in metodo.aceitas)
        else:
            lin.update(status=res["status"], avisos=res.get("erro", "")[:200])
        linhas.append(lin)
    return linhas


def converter_peca(args, p: dict, dist: Path) -> list[dict]:
    """Converte uma peça do Mutopia. Devolve uma linha por partitura tentada."""
    if p["id"] in metodos.METODOS:
        return converter_metodo(args, p, metodos.METODOS[p["id"]], dist)
    fontes = principais(args.trabalho / "fontes" / p["id"])
    # (fonte, partitura do resultado) na ordem; o sufixo -n só existe se houver mais de uma
    itens, falhas = [], []
    for k, ly in enumerate(fontes, 1):
        res = converter_fonte(args, ly, args.trabalho / "res" / f"{p['id']}-{k}", metadados_de(p))
        if res["partituras"]:
            itens += [(args.trabalho / "res" / f"{p['id']}-{k}", ly, x) for x in res["partituras"]]
        else:
            falhas.append(res)
    total = len(itens) + len(falhas)
    linhas, n = [], 0
    for pasta, ly, x in itens:
        n += 1
        ident = f"mutopia-{p['id']}" + (f"-{n}" if total > 1 else "")
        linhas.append(registrar(linha_base(p, ident), x, pasta, dist))
    for res in falhas:
        n += 1
        lin = linha_base(p, f"mutopia-{p['id']}" + (f"-{n}" if total > 1 else ""))
        lin["status"] = res["status"]
        lin["avisos"] = res.get("erro", "")[:200]
        linhas.append(lin)
    if not fontes:
        lin = linha_base(p, f"mutopia-{p['id']}")
        lin.update(status="sem-fonte")
        linhas.append(lin)
    return linhas


def ler_csv(caminho: Path) -> list[dict]:
    if not caminho.exists():
        return []
    with open(caminho, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def gravar_csv(caminho: Path, linhas: list[dict]) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    with open(caminho, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, COLUNAS, lineterminator="\n", extrasaction="ignore")
        w.writeheader()
        w.writerows(sorted(linhas, key=lambda l: (int(l["mutopia_id"]), l["id"])))


def etapa_converter(args) -> int:
    if not args.sem_isolamento and not shutil.which("bwrap"):
        print("erro: `bwrap` não encontrado; não converto fonte de fora sem isolamento",
              file=sys.stderr)
        return 1
    if not (args.ly2mxml / ".venv" / "bin" / "python").exists() or \
            not (args.ly2mxml / "ferramentas").exists():
        print(f"erro: {args.ly2mxml} sem .venv ou ferramentas/ (veja o README do ly2mxml)",
              file=sys.stderr)
        return 1
    pecas = [p for p in escolher(args) if (args.trabalho / "fontes" / p["id"]).exists()]
    if not pecas:
        print("nenhuma peça baixada para converter (rode `baixar`)", file=sys.stderr)
        return 2
    dist = args.dist / "mutopia"
    dist.mkdir(parents=True, exist_ok=True)
    resultado = dist / "_resultado.csv"
    anteriores = ler_csv(resultado)
    feitas = {l["mutopia_id"] for l in anteriores}
    if not args.refazer:
        pecas = [p for p in pecas if p["id"] not in feitas]
    novas = []
    ini = time.time()
    with ThreadPoolExecutor(args.jobs) as ex:
        for p, linhas in zip(pecas, ex.map(lambda p: converter_peca(args, p, dist), pecas)):
            novas += linhas
            print(f"{p['id']:>5} {p['titulo'][:50]:50} " + ", ".join(l["status"] for l in linhas),
                  file=sys.stderr, flush=True)
    refeitas = {p["id"] for p in pecas}
    todas = [l for l in anteriores if l["mutopia_id"] not in refeitas] + novas
    gravar_csv(resultado, todas)
    gravar_csv(args.dist / "mutopia.csv", [l for l in todas if l["status"] == "ok"])
    contagem: dict[str, int] = {}
    for l in novas:
        contagem[l["status"]] = contagem.get(l["status"], 0) + 1
    partes = ", ".join(f"{n} {s}" for s, n in sorted(contagem.items()))
    print(f"{len(pecas)} peças, {len(novas)} partituras: {partes} ({time.time() - ini:.0f} s)")
    ok = sum(l["status"] == "ok" for l in todas)
    print(f"no total: {ok} de {len(todas)} partituras entram (bateram com o MIDI)")
    return 0


# --- linha de comando --------------------------------------------------------------------

def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("etapa", choices=["lista", "baixar", "converter"])
    ap.add_argument("--trabalho", type=Path, default=Path.home() / "dados" / "mutopia")
    ap.add_argument("--ly2mxml", type=Path, default=RAIZ.parent / "ly2mxml")
    ap.add_argument("--dist", type=Path, default=RAIZ / "dist")
    ap.add_argument("--licenca", action="append")
    ap.add_argument("--ids", nargs="+")
    ap.add_argument("--limite", type=int)
    ap.add_argument("-j", "--jobs", type=int, default=2)
    ap.add_argument("--refazer", action="store_true", help="converte de novo as já feitas")
    ap.add_argument("--sem-isolamento", action="store_true")
    args = ap.parse_args(argv)
    return {"lista": etapa_lista, "baixar": etapa_baixar, "converter": etapa_converter}[args.etapa](args)


if __name__ == "__main__":
    sys.exit(main())
