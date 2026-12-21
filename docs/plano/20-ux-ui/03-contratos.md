# 03 - Textos novos, tema e pastas das telas

## Objetivo

Criar o que os outros passos e os testes de aceitação usam:

- os 27 textos novos ou mudados, em pt e en;
- a classe `TemaApp`;
- as funções de pasta do gerador de telas.

Depois deste passo a régua compila (`compila=1`). Nenhuma tela muda ainda.

## Antes de começar

- `just testes` termina com `All tests passed!`.
- `bash docs/plano/20-ux-ui/regua/aceitar.sh R18` falha (não compila).

## Arquivos

- `app/lib/l10n/app_pt.arb` e `app/lib/l10n/app_en.arb` (alterar, pelo script `textos.py`)
- `app/lib/l10n/gerado/*.dart` (regerados por `just l10n`)
- `app/lib/ajustes/tema_app.dart` (criar): cópia de `docs/plano/20-ux-ui/codigo/tema_app.dart`
- `app/screenshots/telas_pastas.dart` (criar): cópia de `docs/plano/20-ux-ui/codigo/telas_pastas.dart`

## O que fazer

1. Na raiz, grave os textos e regere o código de tradução:

   ```bash
   python3 docs/plano/20-ux-ui/textos.py
   just l10n
   ```

   O script imprime `27 textos gravados em app_pt.arb e app_en.arb`.

2. Copie os dois arquivos:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tema_app.dart app/lib/ajustes/
   cp docs/plano/20-ux-ui/codigo/telas_pastas.dart app/screenshots/
   ```

3. Rode os critérios e faça o commit: `Plano 20, passo 03: textos novos, TemaApp e pastas das
   telas`, com a linha `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>` no fim.

## Armadilhas

- Não edite os `.arb` à mão nem os arquivos de `lib/l10n/gerado/`: o script e o `just l10n` fazem
  tudo.
- O `just l10n` imprime um aviso sobre o `l10n.yaml`. É normal.
- `tema_app.dart` ainda não é usado por nenhuma tela. O `flutter analyze` não reclama de arquivo sem
  uso.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh R18` | status 0, `All tests passed!` | falha |
| 2 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R05 nenhum texto"` | status 0, `All tests passed!` | falha |
| 3 | `just testes` | `All tests passed!` | passa |
| 4 | `just analisar` | `No issues found!` | passa |
| 5 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `compila`, de 0 para 1.
- Muda: `itens_ok`, de 0 para 1, e `itens_feitos` passa a ser `R18`.
  - R18 só testa as funções de `telas_pastas.dart`, por isso já passa.
  - R05 ainda não conta, porque depende dos passos 06 e 07.
- Não pode piorar: os campos de catálogo.
