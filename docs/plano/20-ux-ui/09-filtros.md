# 09 - Filtros em duas colunas deitado

## Objetivo

Deitado, a folha de filtros fica em duas colunas, e tudo cabe sem rolar (R10). À esquerda ficam nível, avaliação e sem duplicatas; à direita, origem e ordem.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/filtros.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/filtros.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/filtros.dart app/lib/ui/filtros.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 09: filtros em duas colunas deitado` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- A folha tem `maxWidth: 760`; com menos, a coluna da direita não cabe em 360 dp de altura.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R10"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R10).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
