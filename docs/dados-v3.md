# Dados v3 — PDMX v9 e Mutopia, piano, MXL + MIDI

Esta release reúne os dados que o app Partituras Livres baixa. Não é uma versão
do app: o app baixa daqui (D4), e as releases de dados antigas continuam
disponíveis.

## O que mudou desde a v2

Só o índice (`index.sqlite.gz`, versão `pdmx-v9-piano-3`); as fatias
`mxl-000.zip` e `mid-000.zip` são as mesmas da v2, byte a byte. Os nomes de
compositor foram arrumados (plano 20):

- nomes com a codificação quebrada (mojibake) recuperados do texto do próprio
  MusicXML;
- datas, opus, "Arr. by…", prefixos e endereços tirados do nome;
- grafias do mesmo nome (caixa, acento, pontuação, "Sobrenome, Nome")
  juntadas na forma mais usada.

Compositores distintos: de 2.956 para 2.411. As obras são as mesmas 6.249.

## Conteúdo

- **6.249 partituras para piano**: 5.623 do PDMX e 626 do Mutopia Project, todas com
  MusicXML comprimido (`.mxl`) e MIDI (`.mid`).
- Cada obra traz um **nível de dificuldade de 1 a 100**, avaliado por recursos
  da partitura (D12 e D13). O número é uma estimativa: serve para dizer se a
  peça está perto do que o aluno toca (D16).
- Sem PDF (D2).

## Origem e filtros

- Origem: PDMX v9, publicado no Zenodo (registro 15571083). Arquivos conferidos
  por md5: `PDMX.csv`, `mxl.tar.gz` e `mid.tar.gz`.
- Filtro de licença (D1): só obras com `subset:no_license_conflict`.
- Filtro de instrumento (D11): só obras para piano. Hinos a quatro vozes
  (`Grand Piano`) ficam de fora (D15), e também obras que não estão escritas
  para piano (detector de escrita de piano, que lê o MusicXML).
- Nada foi removido por direitos (D14): as obras entram com a licença que o
  PDMX declara. Quem achar uma obra indevida pode pedir a remoção.

## Mutopia Project

As 626 peças do [Mutopia Project](https://www.mutopiaproject.org) (teclado solo,
domínio público, CC BY e CC BY-SA) estão em LilyPond lá e foram **convertidas
para MusicXML** com o `ly2mxml`. Só entra a partitura cujas notas batem, uma a
uma, com o MIDI que o próprio LilyPond gera. A conversão pode ter defeitos de
desenho; as notas é que foram conferidas.

Cada peça mantém a licença de origem (a convertida de CC BY-SA continua
CC BY-SA). Licença, quem digitou e o endereço da peça aparecem na ficha da obra
e estão dentro do MusicXML (`<rights>`). Notas de CC BY e CC BY-SA: o arquivo é
uma conversão de formato do original.

## Licença e crédito (PDMX)

Os dados são **CC-BY 4.0**. Ao redistribuí-los, dê crédito ao dataset e ao
artigo:

> Long et al., *PDMX: A Large-Scale Public Domain MusicXML Dataset for Symbolic
> Music Processing*, arXiv:2409.10831. Zenodo, DOI
> [10.5281/zenodo.15571083](https://doi.org/10.5281/zenodo.15571083).

O código do app é MIT (ver `LICENSE` no repositório).

## Formato dos arquivos

- `mxl-000.zip` (68 MiB) e `mid-000.zip` (33,5 MiB): ZIP com compressão
  **"store"** (sem compressão). Cada obra é um arquivo dentro do ZIP; o índice
  guarda a fatia, a posição exata dos bytes, o tamanho e o CRC32. O app baixa
  só esses bytes com `Range` (D3).
- `index.sqlite.gz`: índice SQLite comprimido (catálogo, busca, níveis).
  Descomprima com gzip para obter o `index.sqlite`.
- `manifest.json` (no repositório, não nesta release): versão do dataset,
  URLs e sha256 do índice.

## Aviso

Este é um reempacotamento do PDMX feito por terceiros. Não tem relação oficial
com os autores do PDMX, com o Zenodo nem com o MuseScore. "MuseScore" é marca
registrada de seus donos.
