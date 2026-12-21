# 06 - Selo do nível colorido e linha sem nome de arquivo

## Objetivo

Na linha de cada obra (R08), o selo do nível ganha a cor da fase: verde (fácil) a vermelho (difícil). O subtítulo deixa de mostrar o `title` do PDMX, que muitas vezes é o nome do arquivo. A avaliação só aparece quando há avaliações, com estrela em ícone (parte de R05).

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/cores_nivel.dart` (criar): cópia de `docs/plano/20-ux-ui/codigo/cores_nivel.dart`
- `app/lib/ui/linha_obra.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/linha_obra.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/cores_nivel.dart app/lib/ui/cores_nivel.dart
   cp docs/plano/20-ux-ui/codigo/linha_obra.dart app/lib/ui/linha_obra.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 06: selo colorido na linha da obra` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- `linha_obra.dart` importa `cores_nivel.dart`: copie os dois juntos.
- R05 inteiro só passa depois do passo 07, que muda a ficha: neste passo confira só `R05 linha`.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R08"` | status 0, `All tests passed!` | falha |
| 2 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R05 linha"` | status 0, `All tests passed!` | falha |
| 3 | `just testes` | `All tests passed!` | passa |
| 4 | `just analisar` | `No issues found!` | passa |
| 5 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R08).
- R05 só entra no passo 07.
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
