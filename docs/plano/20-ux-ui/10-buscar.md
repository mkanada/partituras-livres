# 10 - Busca vazia com sugestões

## Objetivo

A aba Buscar, vazia, mostra sugestões prontas (Bach, Chopin, Mozart, Satie, Minueto). Um toque preenche o campo e busca (R13). O campo ganha o botão de limpar.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/aba_buscar.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/aba_buscar.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/aba_buscar.dart app/lib/ui/aba_buscar.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 10: sugestões na busca vazia` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- O campo passa a ter um `TextEditingController` próprio, descartado no `dispose`; o arquivo copiado já faz isso.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R13"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R13).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
