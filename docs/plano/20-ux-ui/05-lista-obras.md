# 05 - A lista não fica carregando

## Objetivo

A lista de obras deixa de esperar o banco dos baixados para sair do "carregando" (R09). Com a fila lenta, o spinner ficava girando para sempre embaixo da lista.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/lista_obras.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/lista_obras.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/lista_obras.dart app/lib/ui/lista_obras.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 05: lista sem esperar os baixados` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- A mudança troca um `await atualizarBaixadas()` por `unawaited(...)` (de `dart:async`, já importado no arquivo copiado). Não volte a pôr o `await`.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R09"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R09).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
