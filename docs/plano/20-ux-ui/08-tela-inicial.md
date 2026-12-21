# 08 - Erro de rede em linguagem simples

## Objetivo

Se o catálogo não baixa na abertura, a tela mostra um título e uma frase simples ("Sem conexão com a internet…") e o botão "Tentar de novo", nunca o texto da exceção (R06).

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/tela_inicial.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/tela_inicial.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tela_inicial.dart app/lib/ui/tela_inicial.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 08: erro da abertura em linguagem simples` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- `erroDeRede()` decide pelo texto do erro (SocketException, Failed host lookup, etc.). Erro de outro tipo usa o texto `inicioErroOutro`.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R06"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R06).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
