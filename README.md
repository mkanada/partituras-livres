# Partituras Livres

App Android para baixar, no celular, partituras de piano do acervo
[PDMX](https://doi.org/10.5281/zenodo.15571083): partituras de domínio público
em MusicXML.

> **Em desenvolvimento.** Este repositório começou como um navegador desktop
> (Flutter) e está virando o app Android. Ainda não há versão utilizável.

## Documentação

- Decisões do projeto: [`docs/DECISOES.md`](docs/DECISOES.md)
- Plano passo a passo: [`docs/plano/`](docs/plano/00-visao-geral.md)

## O que o app vai fazer

- Só partituras de piano, cada uma com um nível de dificuldade de 1 a 100
  (D11 e D12).
- Oferece só as obras com licença compatível (`no_license_conflict`, D1), mais partituras do piano-midi.de (Bernd Krueger, CC BY-SA 3.0 DE) geradas automaticamente do MIDI (D20), e as do Instituto Chopin (primeiras edições de Chopin e música polonesa, CC BY 4.0, D21; a partir do `dados-v5`).
- Entrega MusicXML comprimido (`.mxl`). Sem PDF (D2) e sem MIDI (D27).
- Baixa só os bytes de cada partitura, de arquivos hospedados no GitHub
  Releases (D3 e D4).
- Interface em português e inglês (D8). Só Android (D10).

## Como montar (visualizador, D17)

O app usa a renderização (Verovio) e o som do `zywny-comum`. Para compilar,
clone os três repositórios **lado a lado**:

```
IdeaProjects/
├── musescore_browser/        (este repositório)
├── zywny-comum/              (renderização e som; privado por enquanto)
└── verovio_flutter_bridge/   (fork do Verovio 6.4.1; LGPL-3.0)
```

Depois, uma vez por clone: `tool/preparar_visualizador.sh` gera o
`app/assets/verovio_data.zip` e põe as `.so` do Verovio e do motor de som em
`app/android/app/src/main/jniLibs/` (precisa de `cargo`, `cargo-ndk`, os alvos
Android do rustup e o NDK). Para rodar os testes do visualizador no Linux,
defina `VEROVIO_LIBRARY_PATH` com o `libverovio.so` do fork.

## Receitas do dia a dia (`just`)

O `justfile` da raiz reúne os comandos mais usados; `just` sozinho lista todos.

| Receita | O que faz |
|---|---|
| `just tudo` | análise, testes do app e testes de `tool/` (antes de um commit) |
| `just testes` / `just analisar` / `just formatar` | cada uma sozinha |
| `just apk` / `just bundle` | APK por arquitetura / app bundle de release |
| `just telas` | capturas de **todas as telas**, em pé e deitado, em pt e en, claro e escuro |
| `just testes-tool` / `just testes-dart-tool` | testes de `tool/` (Python e Dart) |
| `just amostra` | baixa amostras por `Range` da release de dados e confere |
| `just l10n` / `just visualizador` | regera os textos / prepara o Verovio e o som |

`just telas [idiomas] [indice] [saida] [temas]` grava
`dist/telas/<idioma>/<tema>/<vertical|horizontal>/NN-nome.png` (360×800 dp e
800×360 dp, a 3 px por dp; umas 16 telas por combinação, em torno de 2
minutos). Cada rodada apaga só as pastas dos idiomas e temas que gera. Usa `dist/index.sqlite` se existir, senão o índice de teste de 12 obras.
A tela da partitura precisa do `libverovio.so` (`VEROVIO_LIBRARY_PATH`; o padrão
do `justfile` é o caminho do fork em `~/rust_projects`).

## Licença

- Código: MIT, ver [`LICENSE`](LICENSE).
- Visualizador: o Verovio é LGPL-3.0 e o SoundFont TimGM6mb é GPL-2.0; o
  `zywny-comum` é BSD 2 cláusulas. Créditos completos na tela Sobre do app.
- Dados: o acervo PDMX é CC-BY 4.0. Crédito: Long et al., *PDMX: A
  Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing*,
  arXiv:2409.10831; Zenodo, [DOI 10.5281/zenodo.15571083](https://doi.org/10.5281/zenodo.15571083).
