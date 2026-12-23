"""tool/verovio_seguro.py: uma partitura que derruba o filho não derruba o resto."""

from __future__ import annotations

import os
import signal
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verovio_seguro  # noqa: E402


class _Falsa:
    """Faz o papel da libverovio.so: o conteúdo do arquivo diz o que acontece."""

    def vrvToolkit_loadData(self, tk, dados):
        return dados != b"ruim"

    def vrvToolkit_getPageCount(self, tk):
        return 2

    def vrvToolkit_renderToSVG(self, tk, pagina, _):
        if tk["derruba"] and pagina == 2:
            os.kill(os.getpid(), signal.SIGKILL)


def test_quebras_separa_o_que_cai_e_o_que_nao_abre(tmp_path, monkeypatch):
    class Lib(_Falsa):
        def vrvToolkit_loadData(self, tk, dados):
            tk["derruba"] = dados == b"cai"
            return super().vrvToolkit_loadData(tk, dados)

    monkeypatch.setattr(verovio_seguro, "_toolkit", lambda: (Lib(), {}))
    arquivos = []
    for nome, corpo in (("a", b"ok"), ("b", b"cai"), ("c", b"ruim"), ("d", b"ok")):
        arquivos.append(tmp_path / f"{nome}.musicxml")
        arquivos[-1].write_bytes(corpo)
    achadas = verovio_seguro.quebras(arquivos, 2)
    assert achadas == {arquivos[1]: f"sinal {int(signal.SIGKILL)}", arquivos[2]: "não abriu"}
