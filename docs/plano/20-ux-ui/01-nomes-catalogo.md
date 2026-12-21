# 01 - Módulo que limpa os nomes do catálogo

## Objetivo

Criar em `tool/` o módulo `nomes_catalogo.py`, com os testes dele. Ele recupera os nomes quebrados a
partir do MXL, limpa os nomes de compositor e junta as variantes. O passo 02 o liga ao
`build_index.py`. Neste passo o catálogo ainda não muda.

## Antes de começar

- Árvore limpa: `git status --short` não lista nada fora de `docs/plano/20-ux-ui/`.
- Os testes de `tool/` passam: `just testes-tool` termina com `133 passed`.

## Arquivos

- `tool/nomes_catalogo.py` (criar): cópia de `docs/plano/20-ux-ui/codigo/nomes_catalogo.py`
- `tool/test_nomes_catalogo.py` (criar): cópia de `docs/plano/20-ux-ui/codigo/test_nomes_catalogo.py`

## O que fazer

1. Copie os dois arquivos, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/nomes_catalogo.py docs/plano/20-ux-ui/codigo/test_nomes_catalogo.py tool/
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 01: módulo nomes_catalogo (limpa os nomes de
   compositor)`. A última linha é `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados. Se um teste falhar, pare e relate: o código já foi provado.
- O teste importa `nomes_catalogo` pelo nome. Ele funciona porque o pytest roda os testes de `tool/`
  com essa pasta no caminho, como os outros `test_*.py` dali.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `~/.venvs/partituras-tool/bin/python -m pytest -q tool/test_nomes_catalogo.py` | última linha `47 passed` | falha |
| 2 | `just testes-tool` | última linha `180 passed` (eram 133) | falha |
| 3 | `git status --short tool` | vazio (o commit foi feito) | passa |

## Efeito na régua

- Nenhum campo muda: o `build_index.py` ainda não usa o módulo.
- Não pode piorar: nenhum campo.
