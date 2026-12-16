# Passo 01 — Git e limpeza do repositório

**Objetivo:** pôr o projeto sob controle de versão antes de mudar o código,
e tirar do caminho o que ficou obsoleto.

**Pré-requisitos:** nenhum.

## Tarefas

- [x] `git init` na raiz `musescore_browser/` e branch `main`.
- [x] `.gitignore` na raiz cobrindo:
  - dados grandes: `PDMX.csv`, `*.tar.gz`, `catalog.db`, `extraidas/`, `dist/` (saída dos passos 03/04);
  - chaves: `*.jks`, `*.keystore`, `app/android/key.properties`;
  - o que o `app/.gitignore` já cobre (`build/`, `.dart_tool/`).
- [x] Apagar o legado (decidido em D10):
  - `catalog.db` (176 MB, gerado pelo `make_catalog.py`, não usado pelo app);
  - `tool/make_catalog.py` (substituído pelos scripts dos passos 03/04);
  - `app/linux/` e `app/windows/` (D10: só Android).
- [x] `LICENSE` MIT na raiz (D9).
- [x] Criar o repositório público no GitHub (sugestão:
  `mkanada/partituras-livres`) e fazer o push — ele também hospeda os dados (D4).
- [x] Atualizar o `README.md` da raiz: descrever o novo objetivo (app
  Android) e apontar para `docs/DECISOES.md` e `docs/plano/`.
- [x] Primeiro commit.

## Pronto quando

- `git status` limpo, sem arquivos grandes versionados (`git count-objects -vH` < 5 MB).
- README aponta para as decisões e o plano.
