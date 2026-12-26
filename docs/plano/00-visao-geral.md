# Plano: app Android para baixar partituras de piano do PDMX

Decisões que este plano segue: [`../DECISOES.md`](../DECISOES.md)
(D1 só `no_license_conflict`, D2 sem PDF, D3 fatias ZIP + `Range`,
D4 GitHub Releases, D5 índice SQLite, D6 "Partituras Livres" /
`io.github.mkanada.partituraslivres`, D7 Google Play, D8 pt+en, D9 MIT,
D10 só Android e sem modo offline, D11 só piano, D12 e D13 nível de
dificuldade, D14 revisão de direitos, D15 hinos a quatro vozes fora, D16 critério do nível e
número exato no app).

**Mudança de 2026-12-17:** o app é o mesmo, mas só com partituras de **piano**, e
cada uma traz o **nível de dificuldade**, de 1 a 100, avaliado como na "Leitura
à primeira vista" do zywny-aprendizado. Os projetos são separados quanto a contas: o app não
manda partituras para contas do zywny (aluno ou professor) nem se comunica com
elas. A infraestrutura de renderização e de som do `zywny-comum` é reutilizada
(D17, passo 16b).

## Arquitetura alvo

```
PC (uma vez por versão do dataset)            GitHub Releases              Celular
---------------------------------             ---------------------        -------
PDMX.csv + mxl.tar.gz + mid.tar.gz
   │  selecionar piano, medir, nivelar  (passos 06 a 09)
   │  tool/build_shards.py  (passos 03 e 10)
   ├─► mxl-000.zip … mxl-00N.zip  ──────────►  mxl-*.zip   ◄── HTTP Range ── baixa 1 partitura
   ├─► mid-000.zip                ──────────►  mid-*.zip   ◄── HTTP Range ──      (alguns KB)
   │  tool/build_index.py   (passos 04 e 10)
   └─► index.sqlite.gz            ──────────►  index.sqlite.gz ◄── 1ª abertura
       manifest.json              ──────────►  manifest.json   ◄── toda abertura (versão, URLs, sha256)
```

## Passos

Cada passo é um arquivo. Siga em ordem; cada um tem critérios de "pronto".

| # | Arquivo | Onde | Resumo |
|---|---|---|---|
| 01 | [01-git-e-limpeza.md](01-git-e-limpeza.md) | repo | git, .gitignore, remover legado |
| 02 | [02-obter-dados.md](02-obter-dados.md) | PC | baixar CSV, MXL e MIDI do Zenodo e conferir md5 |
| 03 | [03-gerar-fatias-zip.md](03-gerar-fatias-zip.md) | PC | reempacotar em fatias ZIP "store" |
| 04 | [04-gerar-indice-sqlite.md](04-gerar-indice-sqlite.md) | PC | índice SQLite + FTS5 + manifest |
| 05 | [05-validar-localmente.md](05-validar-localmente.md) | PC | servidor local com Range, amostras |
| 06 | [06-selecionar-piano.md](06-selecionar-piano.md) | PC | filtrar piano de verdade, conferido na partitura |
| 07 | [07-medir.md](07-medir.md) | PC | medir o que cada música exige |
| 08 | [08-nivelar.md](08-nivelar.md) | PC | das medidas ao nível, 1 a 100 |
| 09 | [09-calibrar.md](09-calibrar.md) | PC | conferir os níveis com peças conhecidas |
| 10 | [10-refazer-fatias-e-indice.md](10-refazer-fatias-e-indice.md) | PC | fatias e índice só de piano, com nível |
| 11 | [11-hospedar.md](11-hospedar.md) | GitHub | release `dados-v1` e teste de Range |
| 12 | [12-base-android.md](12-base-android.md) | app | pacote, nome, permissões, assinatura, deps |
| 13 | [13-catalogo-sqlite-no-app.md](13-catalogo-sqlite-no-app.md) | app | baixar índice, consultas, busca |
| 14 | [14-download-por-range.md](14-download-por-range.md) | app | baixar partituras com Range, fila, CRC |
| 15 | [15-salvar-e-compartilhar.md](15-salvar-e-compartilhar.md) | app | Downloads/MediaStore, compartilhar, abrir com |
| 16 | [16-interface-mobile.md](16-interface-mobile.md) | app | telas para celular, seleção, Sobre/créditos |
| 16b | [16b-visualizador-de-partituras.md](16b-visualizador-de-partituras.md) | app | ver e ouvir a partitura no app com o zywny-comum (Verovio, áudio) |
| 17 | [17-testes-e-apk.md](17-testes-e-apk.md) | app | testes, APK release, envio pelo Hermes |
| 18 | [18-publicacao.md](18-publicacao.md) | Play | teste fechado (12 testadores, 14 dias) e produção |
| 19 | [19-acervo-mutopia.md](19-acervo-mutopia.md) | PC, app | **proposta:** peças do Mutopia, de LilyPond para MusicXML com o `ly2mxml` |
| 20 | [20-ux-ui/00-objetivo.md](20-ux-ui/00-objetivo.md) | PC, app | melhorias de UX/UI (17 itens da revisão das telas) e nomes de compositor limpos no catálogo; plano em passos para o Haiku |
| 21 | [21-piloto-midi-partitura.md](21-piloto-midi-partitura.md) | PC | piloto feito: MIDI de execução para partitura **descartado** (0 de 60 boas, D19) |
| 23 | [23-metodos.md](23-metodos.md) | PC, app | métodos de piano (o de Clementi) com aba própria (D24) |
| 24 | [24-correcoes-e-semelhantes.md](24-correcoes-e-semelhantes.md) | PC, app | notas corrigidas por lista (D28) e partituras semelhantes na ficha (D29) |

## Decisões em aberto

- **Nome:** talvez "Partituras de Piano Livres" (D6). Decidir antes do passo 12; o
  `applicationId` não muda depois de publicado.
- (D14 decidida em 2026-12-18: nada sai por direitos.)

**Comece cedo, em paralelo:** recrutar os 12 testadores do teste fechado da
Google Play (D7, passo 18). São 14 dias seguidos de espera depois que o
teste começa.

## Volumes (D1 + D2)

Todos os instrumentos, medidos nos passos 03 e 04 (tabela abaixo). **Só com
piano (passo 10, o que vai para o app):** 5.623 obras (D11, D15 e o detector de
escrita de piano; o censo previa 18.025 antes de tirar os hinos), 1 fatia de MXL
(68,0 MiB) e 1 de MIDI (33,5 MiB), índice de 2,3 MiB (1,3 MiB em gzip).

| Item | Estimativa | Medido |
|---|---|---|
| Obras | 222.856 | 222.856 no filtro; 222.820 com MXL e MIDI |
| MXL | ~1,7 GB, ~9 fatias de 200 MB | 1,62 GB, 8 fatias |
| MIDI | ~0,2 GB, 1 fatia | 1,11 GB, 6 fatias (o tar.gz comprimido era 214 MB) |
| Total hospedado | ~2 GB | 2,72 GB, 14 fatias |
| Índice SQLite comprimido | ~20 MB | 37,5 MiB (39,3 MB), medido no passo 04 |
