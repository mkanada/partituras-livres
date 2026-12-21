# 12 - Tema claro/escuro e pasta "Partituras Livres"

## Objetivo

Os Ajustes ganham a escolha do tema: Sistema, Claro ou Escuro. A escolha fica guardada no aparelho, e
o app inteiro troca de tema na hora (R15). "Usar o padrão" só aparece quando há algo escolhido fora
do padrão. A pasta pública passa a se chamar `Download/Partituras Livres`, com o nome do app, no
texto e no código Android.

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/lib/ajustes/tela_ajustes.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/tela_ajustes.dart`
- `app/lib/main.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/main.dart`
- `app/android/app/src/main/kotlin/io/github/mkanada/partituraslivres/MainActivity.kt` (alterar): 3
  linhas
- `app/lib/ajustes/armazenamento_ajustes.dart` e `app/lib/download/destino_publico.dart` (alterar):
  só um comentário em cada

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tela_ajustes.dart app/lib/ajustes/tela_ajustes.dart
   cp docs/plano/20-ux-ui/codigo/main.dart app/lib/main.dart
   ```

2. Troque `Partituras PDMX` por `Partituras Livres` no Kotlin e nos dois comentários:

   ```bash
   sed -i 's/Partituras PDMX/Partituras Livres/g' \
     app/android/app/src/main/kotlin/io/github/mkanada/partituraslivres/MainActivity.kt \
     app/lib/ajustes/armazenamento_ajustes.dart app/lib/download/destino_publico.dart
   ```

   No `MainActivity.kt` mudam três linhas:
   - o comentário perto da linha 29;
   - `private const val PASTA = "Partituras Livres"`;
   - `private const val PASTA_RELATIVA = "Download/Partituras Livres/"`.

3. Rode os critérios e faça o commit: `Plano 20, passo 12: tema claro/escuro e pasta Partituras
   Livres`, com a linha `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>` no fim.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu.
- O `main.dart` carrega o tema antes do `runApp`, dentro de um `try`. Em teste não há
  SharedPreferences de verdade, e o tema fica em "Sistema".
- Os arquivos já salvos pelo app na pasta antiga continuam lá: o app não os move. É o esperado.
- `grep -rl "Partituras PDMX" app/lib app/android` deve sair vazio. Os `.arb` já foram mudados no
  passo 03.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R15"` | status 0, `All tests passed!` | falha |
| 2 | `grep -rl "Partituras PDMX" app/lib app/android \| wc -l` | `0` | falha |
| 3 | `just testes` | `All tests passed!` | passa |
| 4 | `just analisar` | `No issues found!` | passa |
| 5 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 1 (R15).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
