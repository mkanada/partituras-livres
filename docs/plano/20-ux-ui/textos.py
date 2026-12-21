#!/usr/bin/env python3
"""Plano 20, passo 03: grava nos .arb os textos novos e os mudados das melhorias de UX/UI.

Rode na raiz do projeto: python3 docs/plano/20-ux-ui/textos.py
Pode rodar mais de uma vez (só regrava os mesmos valores). Depois: just l10n.
"""
import json
from pathlib import Path

ARB = Path("app/lib/l10n")

# chave: (pt, en, placeholders ou None)
TEXTOS = {
    # Mudados: "nota" no sentido de avaliação vira "avaliação" (R05).
    "filtrosEstrelas": ("Avaliação mínima", "Minimum rating", None),
    "filtrosEstrelasQualquer": ("Qualquer avaliação", "Any rating", None),
    "filtrosEstrelasDica": (
        "Obras sem avaliação somem quando há um mínimo",
        "Works without a rating are hidden when there is a minimum",
        None,
    ),
    "ordemNota": ("Avaliação", "Rating", None),
    "detNota": ("Avaliação", "Rating", None),
    # Mudados: a pasta passa a se chamar Partituras Livres (R15).
    "ajustesPastaPadrao": (
        "Download/Partituras Livres (padrão)",
        "Download/Partituras Livres (default)",
        None,
    ),
    "situacaoSalvoDownload": (
        "Salvo em Download/Partituras Livres",
        "Saved in Download/Partituras Livres",
        None,
    ),
    # Mudado: o endereço sai do texto e vira um link (R16).
    "sobreCodigo": ("Código-fonte (MIT)", "Source code (MIT)", None),
    # Novos.
    "sobreAbrirCodigo": ("Ver o código no GitHub", "View the code on GitHub", None),
    "maisOpcoes": ("Mais opções", "More options", None),
    "verFechar": ("Fechar", "Close", None),
    "inicioErroTitulo": (
        "Não foi possível baixar o catálogo",
        "Couldn't download the catalog",
        None,
    ),
    "inicioSemRede": (
        "Sem conexão com a internet. Verifique o Wi-Fi ou os dados móveis e tente de novo.",
        "No internet connection. Check Wi-Fi or mobile data and try again.",
        None,
    ),
    "inicioErroOutro": (
        "Algo deu errado ao preparar o catálogo. Tente de novo; se continuar, envie o relatório pela tela Sobre.",
        "Something went wrong while preparing the catalog. Try again; if it keeps happening, send the report from the About screen.",
        None,
    ),
    "detAbrirPagina": ("Abrir a página da peça", "Open the piece's page", None),
    "chipNivel": (
        "Nível {min}–{max}",
        "Level {min}–{max}",
        {"min": {"type": "int"}, "max": {"type": "int"}},
    ),
    "chipAvaliacao": (
        "Avaliação {nota}+",
        "Rating {nota}+",
        {"nota": {"type": "String"}},
    ),
    "chipComDuplicatas": ("Com duplicatas", "With duplicates", None),
    "buscaSugestoes": ("Experimente:", "Try:", None),
    "buscaSugestaoMinueto": ("Minueto", "Minuet", None),
    "baixadosSecaoFila": ("Para baixar", "To download", None),
    "baixadosSecaoErro": ("Com erro", "Failed", None),
    "baixadosSecaoSalvos": ("Salvos", "Saved", None),
    "ajustesTema": ("Tema", "Theme", None),
    "ajustesTemaSistema": ("Sistema", "System", None),
    "ajustesTemaClaro": ("Claro", "Light", None),
    "ajustesTemaEscuro": ("Escuro", "Dark", None),
}


def gravar(idioma, indice):
    caminho = ARB / f"app_{idioma}.arb"
    dados = json.loads(caminho.read_text(encoding="utf-8"))
    for chave, valores in TEXTOS.items():
        dados[chave] = valores[indice]
        if valores[2] is not None:
            dados[f"@{chave}"] = {"placeholders": valores[2]}
    caminho.write_text(
        json.dumps(dados, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    gravar("pt", 0)
    gravar("en", 1)
    print(f"{len(TEXTOS)} textos gravados em app_pt.arb e app_en.arb")
