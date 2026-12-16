#!/usr/bin/env python3
"""Passo 05: baixa amostras de obras por Range, como o app fará (D3).

Uso:
    python3 tool/sample_fetch.py --base http://localhost:8080 --n 200

--base      URL onde estão index.sqlite e as fatias (ex.: servidor sobre dist/)
--db        índice SQLite (padrão: dist/index.sqlite)
--n         quantas obras sortear (padrão: 200)
--seed      semente do sorteio (padrão: 1), para repetir a mesma amostra
--save-dir  se dado, salva os arquivos baixados nessa pasta (para abrir no
            MuseScore ou no editor de MIDI)

Para cada obra sorteada, e para cada tipo que ela tem (MXL e/ou MIDI):
- GET com "Range: bytes=off-(off+len-1)"; tem de voltar 206 com o
  Content-Range certo e exatamente `len` bytes;
- CRC32 dos bytes tem de bater com o `*_crc` do índice;
- conteúdo: MXL é um ZIP completo com META-INF/container.xml e membros
  íntegros; MIDI começa com b"MThd".

Só a biblioteca padrão. Sai com código 1 se alguma amostra falhar.
"""

from __future__ import annotations

import argparse
import io
import random
import re
import sqlite3
import sys
import urllib.error
import urllib.request
import zipfile
import zlib
from dataclasses import dataclass, field
from pathlib import Path

KINDS = ("mxl", "mid")
ZIP_MAGIC = b"PK\x03\x04"
MIDI_MAGIC = b"MThd"
CONTENT_RANGE_RE = re.compile(r"bytes (\d+)-(\d+)/(\d+|\*)")


@dataclass
class Amostra:
    hash: str
    kind: str
    shard: int
    off: int
    length: int
    crc: int


@dataclass
class Resultado:
    amostra: Amostra
    erros: list[str] = field(default_factory=list)
    corpo: bytes = b""

    @property
    def ok(self) -> bool:
        return not self.erros


def url_da_fatia(base: str, kind: str, shard: int) -> str:
    return f"{base.rstrip('/')}/{kind}-{shard:03d}.zip"


def sortear(db: Path, n: int, seed: int) -> list[tuple[str, list[Amostra]]]:
    """Sorteia n obras e devolve, para cada uma, as amostras (MXL e/ou MIDI)."""
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    try:
        linhas = con.execute(
            "SELECT hash, mxl_shard, mxl_off, mxl_len, mxl_crc, "
            "mid_shard, mid_off, mid_len, mid_crc FROM works "
            "WHERE mxl_len IS NOT NULL OR mid_len IS NOT NULL ORDER BY id"
        ).fetchall()
    finally:
        con.close()
    escolhidas = random.Random(seed).sample(linhas, min(n, len(linhas)))
    obras = []
    for h, ms, mo, ml, mc, ds, do, dl, dc in escolhidas:
        am = []
        if ml is not None:
            am.append(Amostra(h, "mxl", ms, mo, ml, mc))
        if dl is not None:
            am.append(Amostra(h, "mid", ds, do, dl, dc))
        obras.append((h, am))
    return obras


def baixar_faixa(url: str, off: int, length: int, timeout: float = 60.0):
    """Devolve (status, Content-Range, corpo). Erros HTTP viram exceção."""
    req = urllib.request.Request(
        url, headers={"Range": f"bytes={off}-{off + length - 1}"}
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.status, resp.headers.get("Content-Range"), resp.read()


def conferir(am: Amostra, status: int, content_range: str | None, corpo: bytes) -> list[str]:
    """Devolve a lista de problemas encontrados (vazia = amostra boa)."""
    erros = []
    if status != 206:
        erros.append(f"status {status}, esperado 206")
    if content_range is None:
        erros.append("sem Content-Range")
    else:
        m = CONTENT_RANGE_RE.fullmatch(content_range.strip())
        esperado = (am.off, am.off + am.length - 1)
        if not m or (int(m.group(1)), int(m.group(2))) != esperado:
            erros.append(f"Content-Range {content_range!r}, esperado bytes {esperado[0]}-{esperado[1]}")
    if len(corpo) != am.length:
        erros.append(f"tamanho {len(corpo)}, esperado {am.length}")
        return erros  # o resto não faz sentido com tamanho errado
    crc = zlib.crc32(corpo) & 0xFFFFFFFF
    if crc != (am.crc & 0xFFFFFFFF):
        erros.append(f"CRC32 {crc:#010x}, esperado {am.crc & 0xFFFFFFFF:#010x}")
    if am.kind == "mxl":
        erros += conferir_mxl(corpo)
    else:
        erros += conferir_midi(corpo)
    return erros


def conferir_mxl(corpo: bytes) -> list[str]:
    if not corpo.startswith(ZIP_MAGIC):
        return ["MXL não começa com PK\\x03\\x04"]
    try:
        with zipfile.ZipFile(io.BytesIO(corpo)) as z:
            if "META-INF/container.xml" not in z.namelist():
                return ["MXL sem META-INF/container.xml"]
            ruim = z.testzip()
            if ruim is not None:
                return [f"MXL com membro corrompido: {ruim}"]
    except zipfile.BadZipFile as e:
        return [f"MXL não é um ZIP válido: {e}"]
    return []


def conferir_midi(corpo: bytes) -> list[str]:
    if not corpo.startswith(MIDI_MAGIC):
        return ["MIDI não começa com MThd"]
    return []


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--base", required=True, help="URL base das fatias")
    ap.add_argument("--db", type=Path, default=Path("dist/index.sqlite"))
    ap.add_argument("--n", type=int, default=200)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--save-dir", type=Path, default=None)
    args = ap.parse_args(argv)

    obras = sortear(args.db, args.n, args.seed)
    print(f"Obras sorteadas: {len(obras)} (seed={args.seed})")

    if args.save_dir:
        args.save_dir.mkdir(parents=True, exist_ok=True)

    obras_ok = 0
    por_tipo = {k: [0, 0] for k in KINDS}  # [ok, total]
    falhas: list[Resultado] = []
    for h, amostras in obras:
        obra_ok = True
        for am in amostras:
            por_tipo[am.kind][1] += 1
            url = url_da_fatia(args.base, am.kind, am.shard)
            res = Resultado(am)
            try:
                status, cr, corpo = baixar_faixa(url, am.off, am.length)
                res.corpo = corpo
                res.erros = conferir(am, status, cr, corpo)
            except (urllib.error.URLError, OSError) as e:
                res.erros = [f"falha de rede: {e}"]
            if res.ok:
                por_tipo[am.kind][0] += 1
                if args.save_dir:
                    ext = "mxl" if am.kind == "mxl" else "mid"
                    (args.save_dir / f"{h}.{ext}").write_bytes(res.corpo)
            else:
                obra_ok = False
                falhas.append(res)
        obras_ok += obra_ok

    for res in falhas:
        am = res.amostra
        print(f"FALHA {am.kind} {am.hash} {am.kind}-{am.shard:03d}.zip "
              f"off={am.off} len={am.length}: {'; '.join(res.erros)}")

    for kind in KINDS:
        ok, total = por_tipo[kind]
        if total:
            print(f"{kind.upper()}: {ok}/{total} amostras boas")
    print(f"Obras com todas as amostras boas: {obras_ok}/{len(obras)}")
    return 0 if obras_ok == len(obras) else 1


if __name__ == "__main__":
    sys.exit(main())
