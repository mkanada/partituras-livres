# Decisões do projeto

Registro das decisões de arquitetura para transformar o navegador de
partituras em um app Android que qualquer pessoa possa usar para baixar
partituras do PDMX no celular.

Plano de implementação: [`plano/`](plano/00-visao-geral.md).

---

## D1 — Usar só o subconjunto `no_license_conflict` (2026-12-16)

**Decisão:** o app só cataloga e oferece as obras com
`subset:no_license_conflict == True` no `PDMX.csv` (222.856 obras, em vez de
254.077).

**Por quê:** 31.221 obras (12,3%) têm metadados de licença em conflito com a
licença interna do arquivo MuseScore. Os autores do PDMX recomendam esse
subconjunto, e um app público não deve redistribuir obras com licença
duvidosa.

---

## D2 — Sem PDF; apenas MXL e MIDI (2026-12-16)

**Decisão:** o `pdf.tar.gz` (9,6 GB) é ignorado. O app oferece apenas
**MusicXML comprimido (`.mxl`)** e **MIDI (`.mid`)**.

**Por quê:** o PDF ocupa ~80% do volume do PDMX. Sem ele, os dados
hospedados caem de ~10,3 GB para ~2 GB (estimativa: ~1,7 GB de MXL e
~0,2 GB de MIDI, já filtrado por D1), o que cabe em qualquer hospedagem
gratuita. O MXL abre no MuseScore e em outros editores, que geram o PDF.

**Fora do escopo por enquanto:** gerar o PDF no celular (ex.: com o
Verovio). Pode voltar como melhoria futura.

---

## D3 — Arquivos hospedados em "fatias" ZIP sem compressão + download parcial (2026-12-16)

**Decisão:** os arquivos não são hospedados soltos (seriam ~446 mil). Um
script no PC reempacota MXL e MIDI em fatias `.zip` de ~200 MB com
**compressão "store"** (sem compressão). Um índice SQLite guarda, para cada
obra, a fatia, a posição exata dos bytes e o tamanho. O app baixa só esses
bytes com um pedido HTTP `Range` (alguns KB por partitura).

**Por quê:**
- O `.tar.gz` original não permite acesso aleatório: para tirar um arquivo
  é preciso descompactar tudo o que vem antes.
- Hospedagens gratuitas limitam a quantidade de arquivos (Hugging Face:
  <100 mil por repositório, <10 mil por pasta).
- Com "store", os bytes de cada arquivo ficam contíguos e legíveis
  diretamente, sem descompactar no celular. MXL e MIDI já são compactos,
  então comprimir de novo quase não ganharia espaço.
- Funciona em qualquer servidor estático que aceite `Range`.

---

## D4 — Hospedagem: GitHub Releases (2026-12-16)

**Decisão:** os pacotes ZIP e o índice são publicados como *assets* de uma
release no repositório público do app (sugestão: `mkanada/partituras-livres`,
tag `dados-v1`). O `manifest.json` fica versionado no repositório e é lido
por `raw.githubusercontent.com`; ele aponta para a tag dos dados.

**Por quê:** com D2 os dados caíram para ~2 GB em ~11 arquivos de até
200 MB, bem abaixo do limite de 2 GiB por asset. É grátis, sem cartão, e
fica junto do código. Hugging Face e Cloudflare R2 continuam como
alternativas; trocar de host é só mudar URLs no `manifest.json`.

**A confirmar no passo 05/06:** que o download dos assets aceita `Range`
(resposta `206`) depois do redirecionamento.

---

## D5 — Catálogo do app em SQLite pronto, não no CSV (2026-12-16)

**Decisão:** o app deixa de ler o `PDMX.csv` (225 MB) a cada abertura.
Baixa uma vez um índice SQLite comprimido (estimativa: ~20 MB em `.gz`),
com busca FTS5 que ignora acentos e aceita qualquer alfabeto.

**Por quê:** ler o CSV no celular leva dezenas de segundos e gasta centenas
de MB de RAM. A busca atual descarta caracteres fora de `a-z0-9à-ÿ`, então
títulos em russo, japonês etc. não são encontrados, e "dvorak" não acha
"Dvořák".

---

## D6 — Nome e identificador do app (2026-12-16)

- Nome: **Partituras Livres** (sem "MuseScore", que é marca registrada).
- `applicationId`/`namespace`: **`io.github.mkanada.partituraslivres`**.
  Não pode mudar depois de publicado na Play.

---

## D7 — Publicação: Google Play (2026-12-16)

**Decisão:** publicar na Google Play, com a conta pessoal existente.

**Consequência:** a conta foi criada depois de 13/11/2023, então a Google
exige um **teste fechado com pelo menos 12 testadores inscritos por 14 dias
seguidos** antes de liberar a produção. Os testadores devem ser recrutados
cedo (ver passo 13). Também é obrigatória uma política de privacidade.

---

## D8 — Idiomas: português e inglês (2026-12-16)

A interface segue o idioma do celular (pt e en), via `flutter_localizations`
e arquivos `.arb`. Nenhum texto fixo na interface.

---

## D9 — Licença do código: MIT (2026-12-16)

Arquivo `LICENSE` na raiz. Os dados continuam sob CC-BY 4.0 (seção abaixo).

---

## D10 — Só Android; sem modo offline por enquanto (2026-12-16)

- Remover as pastas `app/linux/` e `app/windows/`.
- Fora do escopo: modo offline em que o usuário traz o próprio `.tar.gz`
  (melhoria futura) e geração de PDF no celular (D2).
- O legado `catalog.db` e `tool/make_catalog.py` será apagado no passo 01.

---

## Licença dos dados

O pacote PDMX é distribuído sob **CC-BY 4.0**: redistribuir é permitido
desde que se dê crédito ao dataset e ao artigo (Long et al., *PDMX: A
Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing*,
arXiv:2409.10831; Zenodo, DOI 10.5281/zenodo.15571083). O crédito deve
aparecer no README do dataset hospedado e numa tela "Sobre" do app.

**Versão do dataset usada:** PDMX **v9** (Zenodo, registro 15571083).
Arquivos de origem conferidos por md5 em 2026-12-16: `PDMX.csv`,
`mxl.tar.gz` e `mid.tar.gz` (ver passo 02).
