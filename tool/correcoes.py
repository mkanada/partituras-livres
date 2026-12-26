"""Correções conferidas à mão, aplicadas ao montar os dados (D28).

`tool/correcoes.csv`, uma linha por correção:

    hash,campo,compasso,pauta,de,para,vezes,motivo

- campo `nota`: no compasso (o `number` do MusicXML) e na pauta, as notas de altura
  `de` passam a `para` (`F3`, `F#3`, `Bb4`, `F##3`). `vezes` é quantas têm de existir. Entra em
  build_shards.py, no MXL; o MIDI, que o app não baixa (D27), fica como veio.
- campo `song`: o nome da obra no índice (build_index.py).

Se o arquivo não tiver o valor de `de`, a montagem para: a fonte mudou, ou a correção
está errada. O original nunca é alterado.
"""

from __future__ import annotations

import csv
import io
import re
import zipfile
from dataclasses import dataclass
from pathlib import Path

ARQUIVO = Path(__file__).resolve().parent / "correcoes.csv"
CAMPOS = ("nota", "song")
_ALTURA = re.compile(r"([A-G])(##|#|bb|b|)(-?\d)")
_ALTER = {"": 0, "#": 1, "##": 2, "b": -1, "bb": -2}
_ACIDENTE = {0: "natural", 1: "sharp", 2: "double-sharp", -1: "flat", -2: "flat-flat"}
_NOTA = re.compile(r"<note\b.*?</note>", re.S)


@dataclass(frozen=True)
class Correcao:
    hash: str
    campo: str
    de: str
    para: str
    motivo: str
    compasso: str = ""
    pauta: str = ""
    vezes: int = 0


def ler(caminho: Path = ARQUIVO) -> dict[str, list[Correcao]]:
    """{hash: correções}, na ordem do arquivo."""
    saida: dict[str, list[Correcao]] = {}
    with open(caminho, newline="", encoding="utf-8") as f:
        for n, r in enumerate(csv.DictReader(f), 2):
            c = Correcao(r["hash"], r["campo"], r["de"], r["para"], r["motivo"],
                         r["compasso"], r["pauta"], int(r["vezes"] or 0))
            if c.campo not in CAMPOS:
                raise ValueError(f"{caminho}:{n}: campo desconhecido: {c.campo!r}")
            if not (c.hash and c.de and c.para and c.motivo):
                raise ValueError(f"{caminho}:{n}: faltam dados")
            if c.campo == "nota":
                if not (c.compasso and c.pauta and c.vezes > 0):
                    raise ValueError(f"{caminho}:{n}: nota pede compasso, pauta e vezes")
                _altura(c.de), _altura(c.para)
            saida.setdefault(c.hash, []).append(c)
    return saida


def _altura(texto: str) -> tuple[str, int, int]:
    """'F#3' -> ('F', 1, 3)."""
    m = _ALTURA.fullmatch(texto)
    if m is None:
        raise ValueError(f"altura inválida: {texto!r}")
    return m[1], _ALTER[m[2]], int(m[3])


def _altura_da_nota(nota: str) -> tuple[str, int, int] | None:
    passo = re.search(r"<step>\s*([A-G])\s*</step>", nota)
    oitava = re.search(r"<octave>\s*(-?\d+)\s*</octave>", nota)
    if passo is None or oitava is None:
        return None  # pausa
    alter = re.search(r"<alter>\s*(-?\d+)", nota)
    return passo[1], int(alter[1]) if alter else 0, int(oitava[1])


def _trocar(nota: str, para: tuple[str, int, int], acidente: bool) -> str:
    passo, alter, oitava = para
    texto_alter = f"<alter>{alter}</alter>" if alter else ""
    nota = re.sub(
        r"<pitch>.*?</pitch>",
        f"<pitch><step>{passo}</step>{texto_alter}<octave>{oitava}</octave></pitch>",
        nota, count=1, flags=re.S,
    )
    nota = re.sub(r"\s*<accidental\b[^>]*>.*?</accidental>", "", nota, flags=re.S)
    if acidente:  # no MusicXML, vem depois de <type> e dos <dot>
        nota, n = re.subn(
            r"(</type>(?:\s*<dot\b[^>]*/>|\s*<dot\b[^>]*></dot>)*)",
            rf"\1<accidental>{_ACIDENTE[alter]}</accidental>", nota, count=1)
        if n != 1:
            raise ValueError("nota sem <type>: não dá para escrever o acidente")
    return nota


def _corrigir_nota(xml: str, c: Correcao) -> str:
    onde = f"{c.hash}, compasso {c.compasso}, pauta {c.pauta}"
    compassos = list(re.finditer(
        rf'<measure\b[^>]*\bnumber="{re.escape(c.compasso)}"[^>]*>.*?</measure>', xml, re.S))
    if len(compassos) != 1:
        raise ValueError(f"{onde}: esperado um compasso, achei {len(compassos)}")
    de, para = _altura(c.de), _altura(c.para)
    trocadas = 0

    def troca(m: re.Match) -> str:
        nonlocal trocadas
        nota = m[0]
        pauta = re.search(r"<staff>\s*(\d+)", nota)
        if _altura_da_nota(nota) != de or (pauta[1] if pauta else "1") != c.pauta:
            return nota
        trocadas += 1
        # O acidente vale até o fim do compasso: só a primeira leva o sinal.
        return _trocar(nota, para, acidente=de[1] != para[1] and trocadas == 1)

    m = compassos[0]
    novo = _NOTA.sub(troca, m[0])
    if trocadas != c.vezes:
        raise ValueError(f"{onde}: esperadas {c.vezes} notas {c.de}, achei {trocadas}")
    return xml[: m.start()] + novo + xml[m.end():]


def corrigir_mxl(mxl: bytes, correcoes: list[Correcao]) -> bytes:
    """O MXL com as notas corrigidas; o resto do MusicXML fica igual, letra por letra."""
    notas = [c for c in correcoes if c.campo == "nota"]
    if not notas:
        return mxl
    saida = io.BytesIO()
    achou = False
    with zipfile.ZipFile(io.BytesIO(mxl)) as z, zipfile.ZipFile(saida, "w") as novo:
        for info in z.infolist():
            dados = z.read(info)
            if not info.filename.startswith("META-INF") and info.filename.endswith(
                (".xml", ".musicxml")
            ):
                achou = True
                xml = dados.decode("utf-8")
                for c in notas:
                    xml = _corrigir_nota(xml, c)
                dados = xml.encode("utf-8")
            # A data do original: reexecutar gera os mesmos bytes.
            copia = zipfile.ZipInfo(info.filename, info.date_time)
            copia.compress_type = info.compress_type
            copia.external_attr = info.external_attr
            novo.writestr(copia, dados)
    if not achou:
        raise ValueError(f"{notas[0].hash}: MXL sem MusicXML")
    return saida.getvalue()


def corrigir_nomes(obras: list[dict], correcoes: dict[str, list[Correcao]]) -> int:
    """Aplica as correções `song` às obras do índice, no lugar; devolve quantas."""
    n = 0
    for o in obras:
        for c in correcoes.get(o["hash"], []):
            if c.campo != "song":
                continue
            if o["song"] != c.de:
                raise ValueError(f"{c.hash}: esperado o nome {c.de!r}, achei {o['song']!r}")
            o["song"] = c.para
            n += 1
    return n
