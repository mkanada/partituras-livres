# 11 - Níveis: explicação recolhida e fases em grade

## Objetivo

Na aba Níveis, a explicação do nível fica num `ExpansionTile` recolhido. Deitado, as 5 fases ficam numa grade de 3 colunas, todas à vista; cada fase tem a cor dela (R14).

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.
- O passo 06 está feito: o arquivo `app/lib/ui/cores_nivel.dart` existe.

## Arquivos

- `app/lib/ui/aba_niveis.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/aba_niveis.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/aba_niveis.dart app/lib/ui/aba_niveis.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 11: níveis com explicação recolhida e grade` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- Usa `cores_nivel.dart`, criado no passo 06: confira que `app/lib/ui/cores_nivel.dart` existe antes de copiar.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R14"` | status 0, `All tests passed!` | falha |
| 2 | `just testes` | `All tests passed!` | passa |
| 3 | `just analisar` | `No issues found!` | passa |
| 4 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R14).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
