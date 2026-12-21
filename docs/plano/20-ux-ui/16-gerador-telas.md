# 16 - Gerador de telas com temas claro e escuro

## Objetivo

O gerador de capturas acompanha o app novo (R18):

- gera os temas claro e escuro;
- acha as abas na barra de baixo ou na barra lateral;
- abre Ajustes e Sobre pelo menu ⋮;
- captura também a lista filtrada, com os chips;
- mede a caixa da partitura sem a coluna de controles;
- apaga só as pastas do idioma e do tema que vai gerar.

`just telas` ganha o parâmetro `temas`, e o README e o CLAUDE.md passam a falar dele.

## Antes de começar

- Passos 03 a 15 feitos. O comando
  `grep -c larguraColunaControles app/lib/viewer/tela_partitura.dart` imprime um número maior que 0.
- `just testes` termina com `All tests passed!`.

## Arquivos

- `app/screenshots/gerar_telas_test.dart` (alterar): cópia de
  `docs/plano/20-ux-ui/codigo/gerar_telas_test.dart`
- `justfile`, `README.md` e `CLAUDE.md` (alterar): pelo script `docs/plano/20-ux-ui/codigo/docs_telas.py`

## O que fazer

1. Na raiz:

   ```bash
   cp docs/plano/20-ux-ui/codigo/gerar_telas_test.dart app/screenshots/gerar_telas_test.dart
   python3 docs/plano/20-ux-ui/codigo/docs_telas.py
   ```

   O script imprime `justfile: 4 trocas`, `README.md: 2 trocas` e `CLAUDE.md: 1 trocas`. Se
   imprimir `erro:`, pare e relate: ele não gravou nada.

2. Rode os critérios. O 2 gera as telas em pt, no tema escuro, numa pasta de rascunho. Leva cerca de
   1 minuto.
3. Faça o commit: `Plano 20, passo 16: gerador de telas com temas claro e escuro`, com a linha
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>` no fim.

## Armadilhas

- O gerador fica em `app/screenshots/`, fora de `test/`. Por isso o `just testes` não o roda: só o
  critério 2 prova que ele funciona.
- Não rode `just telas` sem parâmetros neste passo: leva vários minutos e grava em `dist/telas/`.
  Use o comando do critério 2, que grava em `app/build/telas-passo16`.
- Rode o script `docs_telas.py` uma vez só. Numa segunda rodada ele acusa `erro:`, porque o texto
  antigo já foi trocado. Isso não estraga nada.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R18"` | status 0, `All tests passed!` | passa |
| 2 | `rm -rf app/build/telas-passo16 && just telas pt "" "$PWD/app/build/telas-passo16" escuro && ls app/build/telas-passo16/pt/escuro/vertical \| wc -l` | status 0; a última linha é um número ≥ 15 | falha |
| 3 | `just --show telas \| grep -c TELAS_TEMAS` | `1` | falha |
| 4 | `just analisar` | `No issues found!` | passa |
| 5 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Nenhum campo muda: R18 já passava desde o passo 03. No fim, `itens_ok=17`.
- Não pode piorar: nenhum campo.
