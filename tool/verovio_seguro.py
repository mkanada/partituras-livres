#!/usr/bin/env python3
"""Abre e desenha cada MusicXML na libverovio.so do app, um processo filho por arquivo.

Uma partitura que derruba o Verovio fecharia o app no celular; aqui só derruba o filho.

    python3 tool/verovio_seguro.py arquivo.musicxml ...   # lista as que quebram
"""

from __future__ import annotations

import ctypes
import os
import signal
import sys
from pathlib import Path

VEROVIO = Path.home() / "rust_projects" / "verovio_flutter_bridge" / "verovio"
LIMITE_S = 60


def _toolkit():
    lib = ctypes.CDLL(os.environ.get("VEROVIO_LIBRARY_PATH")
                      or str(VEROVIO / "bindings" / "dart" / "libverovio.so"))
    lib.vrvToolkit_constructorResourcePath.restype = ctypes.c_void_p
    lib.vrvToolkit_constructorResourcePath.argtypes = [ctypes.c_char_p]
    lib.vrvToolkit_loadData.restype = ctypes.c_bool
    lib.vrvToolkit_loadData.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    lib.vrvToolkit_getPageCount.argtypes = [ctypes.c_void_p]
    lib.vrvToolkit_renderToSVG.restype = ctypes.c_char_p
    lib.vrvToolkit_renderToSVG.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_bool]
    return lib, lib.vrvToolkit_constructorResourcePath(str(VEROVIO / "data").encode())


def _lote(arquivos: list[Path], escrita: int) -> None:
    lib, tk = _toolkit()
    for a in arquivos:
        pid = os.fork()
        if pid == 0:
            signal.alarm(LIMITE_S)
            os.dup2(os.open(os.devnull, os.O_WRONLY), 2)
            if not lib.vrvToolkit_loadData(tk, a.read_bytes()):
                os._exit(3)
            for p in range(1, lib.vrvToolkit_getPageCount(tk) + 1):
                lib.vrvToolkit_renderToSVG(tk, p, False)
            os._exit(0)
        estado = os.waitpid(pid, 0)[1]
        if estado:
            motivo = (f"sinal {os.WTERMSIG(estado)}" if os.WIFSIGNALED(estado)
                      else "não abriu")
            os.write(escrita, f"{motivo}\t{a}\n".encode())


def quebras(arquivos: list[Path], processos: int = 4) -> dict[Path, str]:
    """{arquivo: motivo} dos que derrubam o Verovio, não abrem ou passam do tempo."""
    leitura, escrita = os.pipe()
    filhos = []
    for i in range(processos):
        pid = os.fork()
        if pid == 0:
            os.close(leitura)
            try:
                _lote(arquivos[i::processos], escrita)
                os._exit(0)
            except BaseException as e:  # noqa: BLE001
                print(f"verovio_seguro: {e}", file=sys.stderr)
                os._exit(1)
        filhos.append(pid)
    os.close(escrita)
    with os.fdopen(leitura, encoding="utf-8") as f:
        linhas = f.read().splitlines()
    if any([os.waitpid(p, 0)[1] for p in filhos]):
        raise RuntimeError("um dos processos de conferência falhou")
    return {Path(c): m for m, c in (l.split("\t", 1) for l in linhas)}


if __name__ == "__main__":
    ruins = quebras([Path(a) for a in sys.argv[1:]])
    for arq, porque in sorted(ruins.items()):
        print(porque, arq)
    print(f"{len(ruins)} de {len(sys.argv) - 1} com problema")
    sys.exit(1 if ruins else 0)
