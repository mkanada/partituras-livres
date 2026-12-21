# 04 - Barra lateral deitado, chips do filtro e menu ⋮

## Objetivo

Na casca do app: deitado, a NavigationBar dá lugar a uma NavigationRail (R02). Os filtros ativos aparecem como chips que se desfazem com um toque (R11). Ajustes e Sobre saem dos ícones da barra e vão para um menu ⋮ (R17).

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ui/casca.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/casca.dart`
- `app/lib/ui/chips_filtro.dart` (criar): cópia de `docs/plano/20-ux-ui/codigo/chips_filtro.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/casca.dart app/lib/ui/casca.dart
   cp docs/plano/20-ux-ui/codigo/chips_filtro.dart app/lib/ui/chips_filtro.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 04: lista de chips, menu e barra lateral` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- `casca.dart` importa `chips_filtro.dart`: copie os dois juntos, ou o app não compila.
- Os chips usam os textos `chipNivel`, `chipAvaliacao` e `chipComDuplicatas`, que vêm do passo 03.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R02"` | status 0, `All tests passed!` | falha |
| 2 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R11"` | status 0, `All tests passed!` | falha |
| 3 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R17"` | status 0, `All tests passed!` | falha |
| 4 | `just testes` | `All tests passed!` | passa |
| 5 | `just analisar` | `No issues found!` | passa |
| 6 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Mudam:
  - `itens_ok`, de 1 para 4;
  - `itens_feitos` ganha R02, R11 e R17.
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
