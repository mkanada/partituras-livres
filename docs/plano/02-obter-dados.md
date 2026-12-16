# Passo 02 — Obter os dados do PDMX

**Objetivo:** ter no PC os arquivos de origem, íntegros.

**Pré-requisitos:** passo 01. ~5 GB livres (origem ~2,4 GB + saída ~2 GB).

## Arquivos (Zenodo, registro 15571083, v9)

| Arquivo | Tamanho | md5 |
|---|---|---|
| PDMX.csv | 225,4 MB | `30392ccf38bb63ce70e7afae70f9c88c` |
| mxl.tar.gz | 1,9 GB | `49ffd75ecf5489c0be6d41182eb11ff7` |
| mid.tar.gz | 214,4 MB | `d920a21b2fcd99a56d9c381b39debbb2` |

**Não baixar:** `pdf.tar.gz` (D2), `data.tar.gz`, `metadata.tar.gz`.

## Tarefas

- [ ] Baixar pelo navegador em https://zenodo.org/records/15571083
  (o Zenodo devolveu 403 a acessos automatizados desta máquina; o navegador
  evita o bloqueio).
- [ ] Guardar numa pasta fora do repositório, ex.: `~/dados/pdmx/`.
  O `PDMX.csv` atual na raiz do projeto pode ser reaproveitado se o md5 bater.
- [ ] Conferir: `md5sum PDMX.csv mxl.tar.gz mid.tar.gz`.
- [ ] Anotar em `docs/DECISOES.md` (seção de licença) a versão usada: v9.

## Pronto quando

- Os três md5 conferem com a tabela.
