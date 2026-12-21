# 02 - O build_index.py limpa os nomes

## Objetivo

Ligar o `nomes_catalogo.limpar_obras` ao `tool/build_index.py`. Assim o catálogo gerado sai com os
nomes de compositor limpos, e os campos de catálogo da régua chegam à meta.

## Antes de começar

- Passo 01 feito: o arquivo `tool/nomes_catalogo.py` existe, e
  `~/.venvs/partituras-tool/bin/python -m pytest -q tool` termina com `180 passed`.

## Arquivos

- `tool/build_index.py` (alterar): import no topo, função nova `ler_mxl`, duas linhas em `main`

## O que fazer

1. No topo de `tool/build_index.py`, logo depois da linha `from pathlib import Path`, ponha uma linha
   em branco e:

   ```python
   from nomes_catalogo import limpar_obras
   ```

2. Logo antes de `def contar_compositores(`, crie a função abaixo, com duas linhas em branco antes e
   depois:

   ```python
   def ler_mxl(
       out: Path, fatias: dict[str, list[str]], arquivos: dict[str, dict[str, Fatia]], h: str
   ) -> bytes | None:
       """Os bytes do MXL de [h], lidos da fatia (ZIP "store": o arquivo está
       inteiro a partir de data_offset). Sem MXL, None."""
       f = arquivos.get(h, {}).get("mxl")
       if f is None:
           return None
       with open(out / fatias["mxl"][f.shard], "rb") as arq:
           arq.seek(f.off)
           return arq.read(f.len)
   ```

3. Em `main`, logo depois da linha `obras += mutopia`, acrescente:

   ```python
       limpeza = limpar_obras(obras, lambda h: ler_mxl(out, fatias, arquivos, h))
   ```

4. Ainda em `main`, logo antes da linha que começa com `print(f"  no índice: {len(obras)}`,
   acrescente:

   ```python
       print(f"  nomes arrumados (passo 20): {limpeza}")
   ```

5. Rode os critérios e faça o commit: `Plano 20, passo 02: build_index limpa os nomes de compositor`,
   com a linha `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>` no fim.

## Armadilhas

- `Fatia`, `fatias`, `arquivos` e `out` já existem no `build_index.py`: não crie outros. Em `main`,
  as três variáveis já estão definidas antes de `obras += mutopia`.
- A limpeza tem de vir **antes** de `contar_compositores(obras)`. Se vier depois, a contagem de
  compositores sai com os nomes antigos.
- Não mude `DATASET_VERSION` nem `BASE_URL_PADRAO`: isso é da publicação, que o arquiteto faz depois.
- Não regere `dist/index.sqlite`: a régua gera o índice numa pasta temporária.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/medir.sh catalogo` | `obras=6249`; `comp_total` ≤ 2450; `comp_sem_letra=0`, `comp_quebrados=0`, `obras_quebradas=0`, `comp_com_ano=0`, `comp_arranjo=0`, `comp_variantes=0` | falha |
| 2 | `just testes-tool` | última linha `180 passed` | passa |
| 3 | `git diff HEAD~1 --stat` | só `tool/build_index.py` | passa |

## Efeito na régua

- Mudam:
  - `comp_total` de 2956 para cerca de 2411;
  - `comp_sem_letra`, `comp_quebrados`, `obras_quebradas`, `comp_com_ano`, `comp_arranjo` e
    `comp_variantes` para 0.
- Não pode piorar: `obras` (6249).
