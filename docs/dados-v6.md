# Dados v6 — PDMX v9, Mutopia, piano-midi.de e Instituto Chopin, piano, MXL + MIDI

Esta release reúne os dados que o app Partituras Livres baixa. Não é uma versão
do app: o app baixa daqui (D4), e as releases de dados antigas continuam
disponíveis.

## O que mudou desde a v5

As partituras do **piano-midi.de** foram convertidas de novo (D22):

- a nota curta seguida de silêncio agora é escrita como figura cheia com
  **staccato**, quando isso não aumenta o número de notas e pausas do compasso;
- 5 peças recuperaram notas repetidas que a conversão perdia;
- entraram 2 obras: Beethoven, Patética, 2.º movimento, e Schubert, Sonata D960,
  1.º movimento;
- o nível mudou em 13 peças.

As obras do PDMX, do Mutopia e do Instituto Chopin são as mesmas, com os mesmos
arquivos, nomes e níveis. Versão do índice: `pdmx-v9-piano-6`.

## Conteúdo

- **7.423 partituras para piano**, com MusicXML comprimido (`.mxl`) e MIDI (`.mid`):
  5.623 do PDMX, 626 do Mutopia Project, 273 do piano-midi.de e 901 do Instituto
  Chopin.
- **Nível de dificuldade de 1 a 100** (D12, D13 e D16) em 7.231 obras; 192 ficam
  sem nível.
- Sem PDF (D2).

## Instituto Chopin

As partituras são do [Instituto Fryderyk Chopin](https://nifc.pl)
([chopinscores.org](https://chopinscores.org) e
[polishscores.org](https://polishscores.org)), licença **CC BY 4.0**. O original é
Humdrum; aqui elas foram **convertidas para MusicXML**, e o MIDI foi gerado do
MusicXML. As notas foram conferidas com as do original; o desenho pode ter
defeitos. O crédito e o endereço de cada peça aparecem na ficha da obra.

## Outras fontes

- PDMX v9 (Zenodo, DOI
  [10.5281/zenodo.15571083](https://doi.org/10.5281/zenodo.15571083)), **CC BY 4.0**:
  Long et al., *PDMX: A Large-Scale Public Domain MusicXML Dataset for Symbolic
  Music Processing*, arXiv:2409.10831. Filtros: D1, D11 e D15.
- [Mutopia Project](https://www.mutopiaproject.org): domínio público, CC BY e
  CC BY-SA, convertidas de LilyPond; cada peça mantém a licença de origem.
- piano-midi.de (Bernd Krueger), **CC BY-SA 3.0 DE**: partituras geradas do MIDI (D20 e D22).

## Arquivos

- `mxl-000.zip` (91,8 MiB) e `mid-000.zip` (55,2 MiB): ZIP sem compressão; o app
  baixa só os bytes de cada obra com `Range` (D3).
- `index.sqlite.gz`: catálogo, busca e níveis.
- `manifest.json` (no repositório): versão, URLs e sha256 do índice.

## Aviso

Reempacotamento feito por terceiros, sem relação oficial com as fontes nem com o
MuseScore, marca registrada de seus donos.
