#!/usr/bin/env python3
"""Plano 20, passo 16: justfile, README e CLAUDE.md passam a falar dos temas
claro e escuro nas capturas (`just telas`). Rode na raiz do projeto:

    python3 docs/plano/20-ux-ui/codigo/docs_telas.py

Cada troca precisa achar o texto antigo exatamente uma vez; se não achar (ou
já tiver rodado), para com erro e não grava nada.
"""
import sys
from pathlib import Path

TROCAS = {
    "justfile": [
        (
            "# Gera as capturas de TODAS as telas do app, em pé e deitado.\n",
            "# Gera as capturas de TODAS as telas do app, em pé e deitado, nos temas\n"
            "# claro e escuro.\n",
        ),
        (
            "# 2400×1080). Saem em dist/telas/<idioma>/<vertical|horizontal>/NN-nome.png,\n"
            "# fora do git. Parâmetros: idiomas (\"pt,en\", \"pt\" ou \"en\"), indice (index.sqlite;\n"
            "# por padrão dist/index.sqlite, ou o índice de teste de 12 obras se não existir)\n"
            "# e saida. Exemplos:  just telas  |  just telas pt  |  just telas pt,en dist/index.sqlite /tmp/telas\n",
            "# 2400×1080). Saem em dist/telas/<idioma>/<tema>/<vertical|horizontal>/NN-nome.png,\n"
            "# fora do git. Parâmetros: idiomas (\"pt,en\", \"pt\" ou \"en\"), indice (index.sqlite;\n"
            "# por padrão dist/index.sqlite, ou o índice de teste de 12 obras se não existir),\n"
            "# saida e temas (\"claro,escuro\", \"claro\" ou \"escuro\"). Cada rodada apaga só as\n"
            "# pastas dos idiomas e temas que gera.\n"
            "# Exemplos:  just telas  |  just telas pt  |  just telas pt \"\" \"\" escuro\n",
        ),
        (
            "[doc('Gera as capturas de TODAS as telas, em pé e deitado, em pt e en (dist/telas)')]\n"
            "telas idiomas=\"pt,en\" indice=\"\" saida=\"\":\n",
            "[doc('Gera as capturas de TODAS as telas, em pé e deitado, pt e en, claro e escuro (dist/telas)')]\n"
            "telas idiomas=\"pt,en\" indice=\"\" saida=\"\" temas=\"claro,escuro\":\n",
        ),
        (
            "    export TELAS_IDIOMAS=\"{{ idiomas }}\"\n",
            "    export TELAS_IDIOMAS=\"{{ idiomas }}\"\n"
            "    export TELAS_TEMAS=\"{{ temas }}\"\n",
        ),
    ],
    "README.md": [
        (
            "| `just telas` | capturas de **todas as telas**, em pé e deitado, em pt e en |\n",
            "| `just telas` | capturas de **todas as telas**, em pé e deitado, em pt e en, claro e escuro |\n",
        ),
        (
            "`just telas [idiomas] [indice] [saida]` grava `dist/telas/<idioma>/<vertical|horizontal>/NN-nome.png`\n"
            "(360×800 dp e 800×360 dp, a 3 px por dp; 14 telas por combinação, em torno de 1\n"
            "minuto).",
            "`just telas [idiomas] [indice] [saida] [temas]` grava\n"
            "`dist/telas/<idioma>/<tema>/<vertical|horizontal>/NN-nome.png` (360×800 dp e\n"
            "800×360 dp, a 3 px por dp; umas 16 telas por combinação, em torno de 2\n"
            "minutos). Cada rodada apaga só as pastas dos idiomas e temas que gera.",
        ),
    ],
    "CLAUDE.md": [
        (
            "  pé e deitado, pt e en, em `dist/telas/`) etc.",
            "  pé e deitado, pt e en, claro e escuro, em `dist/telas/`) etc.",
        ),
    ],
}


def main() -> int:
    novos = {}
    for nome, trocas in TROCAS.items():
        texto = Path(nome).read_text(encoding="utf-8")
        for antigo, novo in trocas:
            n = texto.count(antigo)
            if n != 1:
                print(f"erro: {nome}: o texto antigo aparece {n} vezes:\n{antigo}", file=sys.stderr)
                return 1
            texto = texto.replace(antigo, novo)
        novos[nome] = texto
    for nome, texto in novos.items():
        Path(nome).write_text(texto, encoding="utf-8")
        print(f"{nome}: {len(TROCAS[nome])} trocas")
    return 0


if __name__ == "__main__":
    sys.exit(main())
