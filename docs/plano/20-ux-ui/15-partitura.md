# 15 - Partitura no estilo do zywny

## Objetivo

A tela da partitura fica igual à do zywny, em pé e deitado (R01):

- em cima, uma faixa fina com ✕ e o título;
- à direita, uma coluna de controles (tocar, início, página, velocidade);
- nos cantos de baixo, os quartos de círculo do `ScorePager` do zywny-comum.

Nada cobre a pauta.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/viewer/tela_partitura.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/tela_partitura.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tela_partitura.dart app/lib/viewer/tela_partitura.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 15: partitura no estilo do zywny` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- O teste R01 precisa do `libverovio.so`. Sem ele, o `flutter test` pula os testes do visualizador e o critério falha. O `aceitar.sh` já passa o caminho padrão.
- O arquivo exporta `larguraColunaControles` e `alturaFaixaPartitura`, que o gerador de telas usa no passo 16. Não os renomeie.
- Não mexa em `../zywny-comum`: o `ScorePager` e o `PagePager` já estão lá.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R01"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R01).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
