"""Régua do plano 22: mede o MusicXML gerado a partir dos MIDIs do piano-midi.de.

Uso, a partir da raiz do projeto:
  dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py
      [--xml PASTA] [--midis PASTA] [--so-estas id1,id2] [--pares CSV] [--json]

Imprime campo=valor, um por linha (ou JSON com --json). Sai com 0 quando mediu.
Só lê: não grava nada no projeto.

Definições (as mesmas do piloto, tool/piloto_midi/ticks.py e avaliar.py):
  fidelidade   por peça, notas do MIDI achadas no XML com altura, início (0,02 semínima)
               e duração (1/12 de semínima ou 15%). Mediana e 10º percentil.
  fusas        figuras de 32avos ou menores escritas (type no XML).
  tercinas     notas com time-modification.
  pares        notas reais (Mutopia/PDMX) achadas no gerado com mesma altura e início.
Contagens por peça: compassos_fechados, clave_ok, armadura_igual_meta, vozes_max_2.
aceitas: peça com tudo isso e fidelidade >= 0,95 (critério do passo 07).
"""
import argparse
import csv
import json
import os
import sqlite3
import statistics
import sys
import warnings
import xml.etree.ElementTree as ET
import zipfile
from fractions import Fraction
from multiprocessing import Pool
from pathlib import Path

import mido

warnings.filterwarnings("ignore")

RAIZ = Path(__file__).resolve().parents[4]
XML_PADRAO = RAIZ / "dist/pianomidi/mxl"
MIDIS_PADRAO = Path(os.path.expanduser("~/dados/piano-midi.de/midis"))
PARES_PADRAO = RAIZ / "tool/pianomidi_pares.csv"
INDEX_PADRAO = RAIZ / "dist/index.sqlite"
REAL_PDMX_PADRAO = RAIZ / "dist/medir/musicxml"
REAL_MUTOPIA_PADRAO = RAIZ / "dist/mutopia"

TOL_INICIO = 0.02  # semínimas
LIMITE_ACEITE = 0.95
FIGURAS_FUSA = {"32nd", "64th", "128th", "256th"}
BASE_NOTA = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# armadura (nº de sustenidos, negativo = bemóis) de cada tom maior e menor
TONS_MAIORES = {"C": 0, "G": 1, "D": 2, "A": 3, "E": 4, "B": 5, "F#": 6, "C#": 7,
                "F": -1, "Bb": -2, "Eb": -3, "Ab": -4, "Db": -5, "Gb": -6, "Cb": -7}
TONS_MENORES = {"A": 0, "E": 1, "B": 2, "F#": 3, "C#": 4, "G#": 5, "D#": 6, "A#": 7,
                "D": -1, "G": -2, "C": -3, "F": -4, "Bb": -5, "Eb": -6, "Ab": -7}


# ---------------------------------------------------------------- MIDI

def armadura_midi(nome):
    """'Eb' -> -3, 'Dm' -> -1; None se não reconhecer."""
    try:
        if nome.endswith("m"):
            return TONS_MENORES[nome[:-1]]
        return TONS_MAIORES[nome]
    except KeyError:
        return None


def ler_midi(caminho):
    """(notas, ppq, armadura): notas = [(altura, tick_inicio, tick_fim)], como avaliar.notas_ticks."""
    mid = mido.MidiFile(caminho)
    notas, armadura = [], None
    for faixa in mid.tracks:
        t = 0
        abertas = {}
        for msg in faixa:
            t += msg.time
            if msg.type == "key_signature" and armadura is None:
                armadura = armadura_midi(msg.key)
            if msg.type == "note_on" and msg.velocity > 0:
                abertas.setdefault(msg.note, []).append(t)
            elif msg.type in ("note_off", "note_on"):
                if abertas.get(msg.note):
                    notas.append((msg.note, abertas[msg.note].pop(0), t))
    return notas, mid.ticks_per_beat, armadura


def referencia(caminho):
    """([(altura, inicio_em_semínimas, duração_em_semínimas)], armadura) do MIDI original."""
    notas, ppq, armadura = ler_midi(caminho)
    return [(p, on / ppq, (off - on) / ppq) for p, on, off in notas], armadura


# ---------------------------------------------------------------- MusicXML

def _raiz_xml(caminho):
    if str(caminho).lower().endswith(".mxl"):
        with zipfile.ZipFile(caminho) as z:
            alvo = None
            if "META-INF/container.xml" in z.namelist():
                rf = ET.fromstring(z.read("META-INF/container.xml")).find(".//rootfile")
                if rf is not None:
                    alvo = rf.get("full-path")
            if alvo is None:
                alvo = next(n for n in z.namelist()
                            if n.lower().endswith((".xml", ".musicxml")) and not n.startswith("META-INF"))
            return ET.fromstring(z.read(alvo))
    return ET.parse(caminho).getroot()


def _altura(nota):
    p = nota.find("pitch")
    alter = p.findtext("alter")
    return 12 * (int(p.findtext("octave")) + 1) + BASE_NOTA[p.findtext("step")] + (int(float(alter)) if alter else 0)


def _clave_ok(clave, alturas, papel):
    """Pauta direita em sol e esquerda em fá; inverte só se >70% das notas estão a mais de uma oitava do lado errado."""
    padrao = "G" if papel == "direita" else "F"
    if clave == padrao:
        return True
    if not alturas:
        return False
    if papel == "direita" and clave == "F":
        return sum(1 for a in alturas if a < 48) / len(alturas) > 0.7
    if papel == "esquerda" and clave == "G":
        return sum(1 for a in alturas if a > 72) / len(alturas) > 0.7
    return False


def analisar_xml(caminho):
    """Medidas estruturais do MusicXML: fechamento de compassos, clave, armadura, vozes, fusas, tercinas."""
    raiz = _raiz_xml(caminho)
    fifths = None
    pautas = {}  # (parte, pauta) -> {"clave": str|None, "alturas": [int]}
    fechado = True
    vozes_max = 0
    comprimentos = []  # semínimas de cada compasso da primeira parte
    for pi, parte in enumerate(raiz.findall("part")):
        divisoes, (beats, beat_type), pautas_parte = 1, (4, 4), 1
        for medida in parte.findall("measure"):
            soma = {}    # (pauta, voz) -> duração
            vozes = {}   # pauta -> set(voz)
            for el in medida:
                if el.tag == "attributes":
                    if el.findtext("divisions"):
                        divisoes = int(el.findtext("divisions"))
                    tempo = el.find("time")
                    if tempo is not None:
                        beats, beat_type = int(tempo.findtext("beats")), int(tempo.findtext("beat-type"))
                    if el.findtext("staves"):
                        pautas_parte = int(el.findtext("staves"))
                    chave = el.find("key")
                    if fifths is None and chave is not None and chave.findtext("fifths") is not None:
                        fifths = int(chave.findtext("fifths"))
                    for c in el.findall("clef"):
                        dados = pautas.setdefault((pi, c.get("number", "1")), {"clave": None, "alturas": []})
                        if dados["clave"] is None:
                            dados["clave"] = c.findtext("sign")
                elif el.tag == "note":
                    if el.find("grace") is not None:
                        continue
                    pauta = el.findtext("staff", "1")
                    voz = el.findtext("voice", "1")
                    vozes.setdefault(pauta, set()).add(voz)
                    if el.find("chord") is None:
                        soma[(pauta, voz)] = soma.get((pauta, voz), 0) + int(el.findtext("duration", "0"))
                    if el.find("rest") is None:
                        pautas.setdefault((pi, pauta), {"clave": None, "alturas": []})["alturas"].append(_altura(el))
            esperado = Fraction(beats * 4 * divisoes, beat_type)
            if pi == 0:
                comprimentos.append(Fraction(beats * 4, beat_type))
            for s in range(1, pautas_parte + 1):
                da_pauta = {v: t for (p, v), t in soma.items() if p == str(s)}
                if not da_pauta or any(t != esperado for t in da_pauta.values()):
                    fechado = False
            for conj in vozes.values():
                vozes_max = max(vozes_max, len(conj))
    ordem = sorted((k for k, d in pautas.items() if d["alturas"]), key=lambda k: (int(k[0]), int(k[1])))
    clave_ok = len(ordem) == 2 and _clave_ok(pautas[ordem[0]]["clave"], pautas[ordem[0]]["alturas"], "direita") \
        and _clave_ok(pautas[ordem[1]]["clave"], pautas[ordem[1]]["alturas"], "esquerda")
    return {
        "fechado": fechado,
        "clave_ok": clave_ok,
        "fifths": fifths,
        "vozes_max": vozes_max,
        "fusas": sum(1 for e in raiz.iter("type") if (e.text or "").strip() in FIGURAS_FUSA),
        "tercinas": sum(1 for _ in raiz.iter("time-modification")),
        "comprimentos": comprimentos,
    }


def _notas_partitura(caminho):
    import partitura as pt

    na = pt.utils.music.ensure_notearray(pt.load_musicxml(str(caminho)))
    return [(int(n["pitch"]), float(n["onset_quarter"]), float(n["duration_quarter"])) for n in na]


def fidelidade(ref, caminho):
    """Fração das notas de ref achadas no XML com altura, início e duração (como ticks.fidelidade)."""
    got = {}
    for p, on, d in _notas_partitura(caminho):
        got.setdefault(p, []).append((on, d))
    for v in got.values():
        v.sort()
    ok = 0
    for p, on, d in ref:
        lista = got.get(p, [])
        for i, (go, gd) in enumerate(lista):
            if abs(go - on) < TOL_INICIO:
                if abs(gd - d) <= max(1 / 12, 0.15 * d):
                    ok += 1
                lista.pop(i)
                break
    return ok / (len(ref) or 1)


def _alinhado(notas):
    """Inícios medidos a partir da primeira nota (anacruse do arquivo não entra)."""
    com_duracao = [(p, on) for p, on, d in notas if d > 0]
    if not com_duracao:
        return []
    inicio = min(on for _, on in com_duracao)
    return [(p, on - inicio) for p, on in com_duracao]


def notas_iguais(gerado, real):
    """Fração das notas reais achadas no gerado com a mesma altura e início (até o menor nº de compassos)."""
    ag, ar = analisar_xml(gerado), analisar_xml(real)
    n = min(len(ag["comprimentos"]), len(ar["comprimentos"]))
    if n == 0:
        return None
    limite = min(sum(ag["comprimentos"][:n]), sum(ar["comprimentos"][:n]))
    ref = [(p, on) for p, on in _alinhado(_notas_partitura(real)) if on < limite]
    got = {}
    for p, on in _alinhado(_notas_partitura(gerado)):
        if on < limite:
            got.setdefault(p, []).append(on)
    for v in got.values():
        v.sort()
    achadas = 0
    for p, on in ref:
        lista = got.get(p, [])
        for i, go in enumerate(lista):
            if abs(go - on) < TOL_INICIO:
                achadas += 1
                lista.pop(i)
                break
    return achadas / len(ref) if ref else None


# ---------------------------------------------------------------- por peça

def avaliar_peca(par):
    """par = (id, caminho_midi, caminho_xml|None). Devolve o veredito da peça."""
    ident, midi, xml = par
    r = {"id": ident, "convertida": False, "compassos_fechados": False, "clave_ok": False,
         "armadura_igual_meta": False, "vozes_max_2": False, "fidelidade": None,
         "fusas": None, "tercinas": None, "notas_ref": None, "aceita": False}
    if xml is None:
        r["erro"] = "sem MusicXML"
        return r
    try:
        ref, armadura = referencia(midi)
        info = analisar_xml(xml)
        fid = fidelidade(ref, xml)
    except Exception as e:  # noqa: BLE001
        r["erro"] = repr(e)[:200]
        return r
    r.update(
        convertida=True,
        notas_ref=len(ref),
        compassos_fechados=info["fechado"],
        clave_ok=info["clave_ok"],
        armadura_igual_meta=armadura is not None and info["fifths"] == armadura,
        vozes_max_2=info["vozes_max"] <= 2,
        fidelidade=round(fid, 4),
        fusas=info["fusas"],
        tercinas=info["tercinas"],
    )
    r["aceita"] = (r["compassos_fechados"] and r["clave_ok"] and r["armadura_igual_meta"]
                   and r["vozes_max_2"] and r["fidelidade"] >= LIMITE_ACEITE)
    return r


def _pct10(valores):
    ordenados = sorted(valores)
    return ordenados[min(len(ordenados) - 1, int(0.1 * len(ordenados)))]


def agregar(linhas, pares, pecas):
    ok = [l for l in linhas if l["convertida"]]
    fid = [l["fidelidade"] for l in ok]
    return {
        "pecas": pecas,
        "convertidas": len(ok),
        "compassos_fechados": sum(l["compassos_fechados"] for l in ok),
        "clave_ok": sum(l["clave_ok"] for l in ok),
        "armadura_igual_meta": sum(l["armadura_igual_meta"] for l in ok),
        "vozes_max_2": sum(l["vozes_max_2"] for l in ok),
        "fidelidade_mediana": round(statistics.median(fid), 4) if fid else None,
        "fidelidade_p10": _pct10(fid) if fid else None,
        "fusas_por_peca_mediana": statistics.median([l["fusas"] for l in ok]) if ok else None,
        "tercinas_por_peca_mediana": statistics.median([l["tercinas"] for l in ok]) if ok else None,
        "pares_notas_iguais_mediana": round(statistics.median(pares), 4) if pares else None,
        "pares_medidos": len(pares),
        "aceitas": sum(l["aceita"] for l in ok),
    }


def _achar_xml(pasta, ident):
    for nome in (f"{ident}.musicxml", f"{ident}.pt.musicxml", f"{ident}.mxl"):
        if (pasta / nome).is_file():
            return pasta / nome
    return None


def _caminho_real(index, work_id, real_pdmx, real_mutopia):
    with sqlite3.connect(f"file:{index}?mode=ro", uri=True) as con:
        linha = con.execute("select hash from works where id=?", (work_id,)).fetchone()
    if not linha:
        return None
    h = linha[0]
    if h.startswith("mutopia-"):
        return real_mutopia / f"{h}.mxl"
    return real_pdmx / f"{h}.musicxml"


def medir_pares(args, xml_por_id):
    """Notas iguais contra a obra real, só para pares com certeza 'certa' e XML gerado."""
    if not args.pares.is_file() or not args.index.is_file():
        return []
    valores = []
    with open(args.pares, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha.get("certeza", "").strip() != "certa":
                continue
            ident = linha["arquivo"].strip()
            if ident.endswith(".mid"):
                ident = ident[:-4]
            gerado = xml_por_id.get(ident)
            if gerado is None:
                continue
            real = _caminho_real(args.index, int(linha["work_id"]), args.real_pdmx, args.real_mutopia)
            if real is None or not real.is_file():
                continue
            try:
                v = notas_iguais(gerado, real)
            except Exception:  # noqa: BLE001
                v = None
            if v is not None:
                valores.append(v)
    return valores


def _fmt(v):
    if v is None:
        return "n/d"
    if isinstance(v, float):
        return f"{v:g}"
    return str(v)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Régua do plano 22 (MIDI como fonte).")
    ap.add_argument("--xml", type=Path, default=XML_PADRAO, help="pasta dos MusicXML/MXL gerados")
    ap.add_argument("--midis", type=Path, default=MIDIS_PADRAO, help="pasta dos MIDIs do piano-midi.de")
    ap.add_argument("--so-estas", default=None, help="ids separados por vírgula (nome do MIDI sem .mid)")
    ap.add_argument("--pares", type=Path, default=PARES_PADRAO, help="CSV arquivo,work_id,certeza")
    ap.add_argument("--index", type=Path, default=INDEX_PADRAO, help="index.sqlite (obras reais)")
    ap.add_argument("--real-pdmx", type=Path, default=REAL_PDMX_PADRAO)
    ap.add_argument("--real-mutopia", type=Path, default=REAL_MUTOPIA_PADRAO)
    ap.add_argument("--processos", type=int, default=4)
    ap.add_argument("--json", action="store_true", help="imprime JSON em vez de campo=valor")
    a = ap.parse_args(argv)

    if not a.midis.is_dir():
        print(f"pasta de MIDIs inexistente: {a.midis}", file=sys.stderr)
        return 2
    if not a.xml.is_dir():
        print(f"pasta de XML inexistente: {a.xml}", file=sys.stderr)
        return 2
    # conjunto de peças: sem as cópias *_format0.mid e sem os 5 bk_xmas* (sem compositor, fora do escopo)
    ids = sorted(f[:-4] for f in os.listdir(a.midis)
                 if f.endswith(".mid") and not f.endswith("_format0.mid") and not f.startswith("bk_xmas"))
    if a.so_estas:
        pedidos = [i.strip() for i in a.so_estas.split(",") if i.strip()]
        faltam = [i for i in pedidos if i not in ids]
        if faltam:
            print(f"MIDI inexistente: {','.join(faltam)}", file=sys.stderr)
            return 2
        ids = sorted(set(pedidos))
    if not ids:
        print("nenhum MIDI para medir", file=sys.stderr)
        return 2

    xml_por_id = {i: _achar_xml(a.xml, i) for i in ids}
    tarefas = [(i, a.midis / f"{i}.mid", xml_por_id[i]) for i in ids]
    if a.processos > 1:
        with Pool(a.processos) as pool:
            linhas = pool.map(avaliar_peca, tarefas)
    else:
        linhas = [avaliar_peca(t) for t in tarefas]
    pares = medir_pares(a, {i: p for i, p in xml_por_id.items() if p is not None})
    r = agregar(linhas, pares, len(ids))

    if a.json:
        print(json.dumps(r, ensure_ascii=False, indent=2))
    else:
        for k, v in r.items():
            print(f"{k}={_fmt(v)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
