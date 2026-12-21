# 14 - Baixados por obra, em seções

## Objetivo

Na aba Baixados (R07):

- uma linha por obra, com os formatos (MXL, MIDI) dentro dela;
- três seções: "Para baixar", "Com erro" e "Salvos";
- "Tentar de novo" na própria linha do erro;
- puxar para atualizar;
- caixas de marcar só depois do toque longo.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/baixados/tela_baixados.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/tela_baixados.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tela_baixados.dart app/lib/baixados/tela_baixados.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 14: baixados por obra, em seções` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- O arquivo agrupa as tarefas pelo `obraId`. Não mude `download/queue.dart`: o agrupamento é só da tela.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R07"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R07).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
