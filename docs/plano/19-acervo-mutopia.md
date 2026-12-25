# Passo 19 — Acervo do Mutopia (LilyPond → MusicXML)

**Estado: concluído (tarefas 1 a 4; dados publicados e testados no celular).** O conversor foi corrigido e medido nas 598 peças (2026-12-19:
87,3% batem com o MIDI). As 626 peças de piano estão publicadas desde a
release `dados-v2`, com todas as licenças (decisão 2 abaixo).

**Objetivo:** acrescentar ao catálogo peças de piano do
[Mutopia](https://www.mutopiaproject.org), que publica em LilyPond (`.ly`),
convertidas para MusicXML. A conversão roda só no PC, como os passos 06 a 10; o
app continua recebendo MXL e MIDI e não sabe que existe LilyPond.

**Pré-requisitos:** passo 10. Não atrasa o 18: cabe durante os 14 dias do teste
fechado, como dados novos.

## O conversor já existe: `ly2mxml`

Não é preciso escrever outro. O `../ly2mxml` (GitHub `mkanada/ly2mxml`) já faz
isso, com foco em piano do Mutopia: o próprio LilyPond 2.26 interpreta o arquivo,
um engraver em Scheme registra cada evento já resolvido, e o Python (music21)
monta o MusicXML. O MIDI do LilyPond serve de gabarito, nota por nota.

| Alternativa | Avaliação |
|---|---|
| **`ly2mxml`** | Escolhida. Detalhes abaixo. |
| `python-ly` 0.9.10 (o do Frescobaldi) | Lê o texto sem executar o LilyPond; funções em Scheme e arquivos complexos são o ponto fraco. Não testada. |
| `ly-to-musicxml` 0.1.1 (PyPI, maio de 2026) | Mesma ideia do `ly2mxml` (executa o LilyPond). Uma única versão; a documentação cita repetições desdobradas e não cita apojaturas. Não testada. |
| `lilypond-export` (openLilyLib) | Protótipo; o README fala em partituras bem simples. |
| Exportação do próprio LilyPond | Não encontrada. O `musicxml2ly` faz o caminho contrário. |

### O que foi medido (2026-12-18)

- 69 de 69 testes do `ly2mxml` passam.
- Resumo versionado (2026-10-07): 31 peças, 34 partituras, todas as notas
  comparadas batem com o MIDI. **São as peças usadas no desenvolvimento**: não
  diz quanto acerta em peça nova.
- As 34 partituras nas ferramentas deste projeto: 34 medidas e 34 niveladas,
  sem erro; 27 passam no filtro de piano. MXL médio de 8 KB.
- As 7 barradas são piano de verdade. Seis pelo filtro de claves, que exige sol
  e fá no **início** (K. 545, Clair de Lune, Arabesque nº 1, `sonatensatz` e as
  duas partes de um Diabelli a quatro mãos); uma pelo limite de 200 compassos
  (Schubert D. 899 nº 2, 284).

### Amostra de 50 peças novas (2026-12-18)

Sorteadas entre as 568 não usadas no desenvolvimento (semente 20261218),
desenhadas pelo LilyPond e, depois de convertidas, pelo Verovio, e comparadas à
vista: 71 dos 147 pares de páginas das convertidas, com a página 1 de todas. O
resto só por script.

- **45 de 50 converteram; 43 de 50 com todas as notas iguais às do MIDI.** As
  outras duas: 3701/3705 (`biga`) e 2454/2458 (Tchaikovsky op. 37, agosto).
- As 5 falhas: pedal *una corda* quebra o conversor (Chopin op. 28 nº 15);
  `convert-ly` não é aplicado aos arquivos de `\include` (Balada nº 1); Scheme
  antigo que o LilyPond 2.26 recusa (BWV 848, `Traviata_01`,
  Fantaisie-Impromptu).
- **Bater com o MIDI não garante partitura boa.** Só 8 das 45 têm apenas
  defeitos cosméticos.

| Defeito na partitura convertida | Peças (de 45) |
|---|---|
| Acidente que falta: o pianista toca a nota errada (15 notas; 9 lugares conferidos na imagem) | 8 |
| Tremolo abreviado vira nota longa; com quiáltera, o ritmo fica ilegível (Schubert D. 899 nº 1) | 6 |
| Vozes trocadas (a de cima com haste para baixo), em 19% a 74% dos compassos | 9 |
| Ligadura que cruza pautas ou páginas, por número repetido entre elas | 11 |
| Dinâmica perdida, toda ou quase toda | 19 |
| *D.C.*, *Fine* e segno perdidos | 2 |
| Cadência sem compasso espremida e sem feixes, ilegível | 2 |

Também visto: trinado longo perdido, fermata de pausa deslocada para a nota
seguinte, nome de glifo impresso como texto (`scripts.turn`), pauta vazia a mais
(K. 545), acidentes repetidos no mesmo compasso, feixes refeitos por tempo e
andamento escrito entre as pautas.

**Não medido nesta amostra:** as outras peças.

### Correções no conversor (2026-12-19)

Os defeitos acima foram corrigidos no `ly2mxml` (18 passos, com documentos e
régua em `docs/planos/correcoes/` de lá; commits locais, sem push). O MusicXML
passou a copiar o que o LilyPond **imprimiu**, em vez de o music21 deduzir. Um
script conta os erros de leitura, símbolo por símbolo, contra o LilyPond:

| Erros de leitura | 50 peças da amostra | 50 peças novas |
|---|---|---|
| Não convertem | 6 → 0 | 2 → 0 |
| Acidentes | 2120 → 0 | 2354 → 0 |
| Quiálteras | 1516 → 0 | 810 → 0 |
| Direção da haste | 41558 → 1 | 45570 → 0 |
| Dinâmicas | 614 → 0 | 409 → 0 |
| Ligaduras de expressão | 690 → 0 | 473 → 0 |
| Pedais | 324 → 0 | 143 → 0 |
| Repetições | 4 → 2 | 32 → 6 |

As 50 novas (semente 20261219) são outras, sorteadas entre as que o LilyPond 2.26
compila: 4 das 54 sorteadas ficaram de fora porque nem ele as abre. Na primeira
rodada elas mostraram 4 defeitos novos, corrigidos em seguida; os números da
tabela são de depois. As 31 peças de desenvolvimento continuam iguais ao MIDI.

### As 598 peças (2026-12-19)

`tool/mutopia.py` rodou nas 598 de teclado solo, de todas as licenças, no
`bwrap`, com o conversor já corrigido: 1051 s, 3 peças por vez. 753 partituras
(algumas peças têm vários `.ly` ou `\score`).

| | Peças | |
|---|---|---|
| Todas as partituras batem com o MIDI | **522 de 598** | **87,3%** (o critério era 80%) |
| Domínio público | 337 de 386 | 87,3% |
| CC BY-SA | 116 de 141 | 82,3% |
| CC BY | 69 de 71 | 97,2% |

As 76 que ficaram de fora:

| Causa | Peças |
|---|---|
| O LilyPond 2.26 recusa o arquivo (`\override` solto, `\deprecatedcresc`, Scheme antigo, `MarkEvent`) ou não acha nota nele | 36 (1 delas com outra partitura boa) |
| O MIDI difere em alguma nota | 32 (4 delas com outra partitura boa) |
| O `convert-ly` falha | 6 |
| Erro interno do conversor (`IndexError`) | 2 |

Saída: 659 partituras (MXL de 7,5 MB no total, o maior com 100 KB; MIDI de 4,7 MB;
nenhum ZIP corrompido), 207 delas com algum aviso. **Isto mede só notas contra o
MIDI**; a amostra de 50 mostrou que isso não garante partitura boa, mas os
defeitos de leitura que ela achou foram corrigidos (acima). Falta: filtro de
piano e de quatro mãos, nível, duplicatas e a ficha com licença (tarefas 2 e 3, feitas depois).

### Limites conhecidos do conversor

- Barra de colcheia que liga notas das duas pautas é desenhada em pedaços.
- As repetições que sobram existem na música, mas o LilyPond não as desenha,
  porque outra barra as cobre; no MusicXML aparecem.
- Uma peça com pausa de vários compassos sai com uma pausa por compasso.
- Arquivo que o próprio LilyPond 2.26 não compila não converte.

## O acervo

788 peças com piano no Mutopia, **598 para teclado solo** (461 piano; 137 cravo,
clavicórdio ou piano). Todos os fontes estavam disponíveis. 39 peças têm vários
`.ly`, e as versões vão da 2.4 à 2.19 (o `convert-ly` atualiza).

| Licença | Peças |
|---|---|
| Domínio público | 386 |
| CC BY (2.5, 3.0, 4.0) | 71 |
| CC BY-SA (2.5, 3.0, 4.0) | 141 |

**Expectativa:** em quantidade é pouco (no máximo uns 10% sobre as 5.623), e há
repetição: Chopin, Mozart e Debussy já têm mais peças no catálogo do que lá. O
ganho é de qualidade (edições revisadas, com fonte citada) e de alguns autores
com pouca coisa hoje: Burgmüller (19 lá, 5 aqui), Dussek (6 e 1), Kuhlau (3 e 1).

## Tarefas

### 1. Medir em peças novas (decide se o passo segue)

- [x] Converter as 598 e anotar por peça: converteu, bateu com o MIDI, avisos.
  Feito em 2026-12-19 (resultado abaixo).
- [x] **Isolar a conversão.** Um `.ly` é código: o LilyPond executa o Scheme
  que vier nele. Rodar sem rede e com o disco só para leitura (`bwrap`), fora a
  pasta de saída. Uma busca por texto não achou comandos de sistema nas 598,
  mas isso não substitui o isolamento. Feito em `tool/mutopia.py`: sem `bwrap`
  ele se recusa a converter.
- [x] **Seguir se** pelo menos 80% converterem com todas as notas iguais às do
  MIDI. Abaixo disso, corrigir no `ly2mxml` as causas mais comuns e repetir.
  **87,3%: segue.**
- [x] Conferir à vista 20 sorteadas, LilyPond ao lado do Verovio: feito com 50
  (acima).
- [x] **Antes de publicar qualquer peça**, corrigir no `ly2mxml`, nesta ordem:
  acidentes, tremolo, hastes e vozes, número das ligaduras, dinâmicas.
  Depois repetir as mesmas 50. Feito em 2026-12-19 (acima).

### 2. Trazer para os dados (`tool/`)

- [x] `tool/mutopia.py`: baixa do site a lista e os fontes, chama o `ly2mxml` e
  grava `dist/mutopia/` (`.mxl`, `.mid`) e `mutopia.csv`. **Só entra a
  partitura que bate inteira com o MIDI.** Escrito e testado em 2 peças
  (2026-12-19); rodado nas 598 em 2026-12-19 (acima). Uso, em três etapas que retomam
  de onde pararam: `python3 tool/mutopia.py lista`, `baixar`, `converter`
  (`--licenca`, `--ids`, `--limite`, `-j`). Por padrão só domínio público (386).
  `dist/mutopia/_resultado.csv` guarda todas as tentadas, para medir a taxa de
  80% da tarefa 1.
- [x] Identificador estável: `mutopia-<id>`, com `-<n>` se houver várias
  partituras (já feito por `tool/mutopia.py`). Quatro mãos, voz + piano e peça
  de uma pauta ficam fora pelo número de pautas (abaixo).
- [x] Filtro de piano com uma regra de claves menos rígida **só para esta
  fonte** (`tool/mutopia_piano.py`, feito em 2026-12-20): uma parte, duas pautas,
  8 notas ou mais na pauta 2, de 4 a 200 compassos; sem exigir sol e fá. Não
  afrouxar para o PDMX: lá a regra também tira hinos (D15). Das 659
  partituras, **626 entram** e 33 saem (23 com mais de 200 compassos, 5 com
  quatro pautas, 2 com três, 1 com uma, 1 com seis e 1 com oito). O XML vai para `dist/medir-mutopia/musicxml/`.
- [x] Medir e nivelar com `tool/medir` e `tool/nivelar`, sem mudança (só os
  caminhos): `dart run bin/medir_piano.dart --csv ../../dist/mutopia-piano.csv
  --xml ../../dist/medir-mutopia/musicxml --out ../../dist/mutopia-medidas.jsonl`
  e `dart run bin/nivelar.dart --medidas ../../dist/mutopia-medidas.jsonl
  --saida ../../dist/mutopia-niveis.jsonl`. **613 de 626 com nível**; 13 sem
  medida (fórmula de compasso ilegível, ex. `w4mbws3`, ou nota sem tempo no
  Verovio). Mediana 46, p90 62; 594 com confiança baixa (o app não mostra
  confiança, D16). A confiança baixa é de esperar: nenhuma dessas peças esteve
  na calibração. **Não medido:** se o nível dessas peças está perto do certo.
- [x] `build_shards.py --mutopia dist` põe as peças nas mesmas fatias do PDMX
  (nome `mutopia-<id>.mxl|mid`) e `build_index.py --mutopia dist` as acrescenta
  ao índice (`source`, `source_url`, `attribution`, licença em código). O
  `--niveis` é um só: junte `niveis.jsonl` e `mutopia-niveis.jsonl`. Testado em
  pasta de rascunho (sem mexer em `dist/`): 6249 obras, 626 do Mutopia, índice
  de 1,4 MiB comprimido.
- [x] Duplicata (`tool/mutopia_duplicatas.py`): compositor (sobrenome) e
  opus/catálogo inteiros no título da obra do PDMX. **Conservador:** opus que
  aparece em mais de uma partitura do Mutopia (movimentos, prelúdio e fuga) não
  é comparado, porque marcaria um movimento solto como cópia. **16 de 626**
  marcadas (`dedup = 0`; conferidas à vista em `dist/mutopia-duplicatas.csv`,
  todas cópias de verdade). Peça sem opus nunca é marcada, então há mais cópias
  do que as 16; é o lado mais seguro, pois esconder uma peça única é pior que
  mostrar duas.

### 3. Licença e crédito (índice e app)

- [x] Colunas `source`, `source_url` e `attribution` em `works`;
  `schema_version` 3 (feito em 2026-12-20; o índice de dados em `dist/` já foi
  regerado com o esquema 3, e a release publicada ainda é a 2). O app lê as
  colunas pelo nome (`SELECT *`), então o app atual ignora as novas e não
  precisa de `min_app_version`. Conferido lendo o código, não num app antigo.
- [x] Na ficha da obra: licença por extenso, origem, crédito e link da peça
  (`ui/licenca.dart`, `ui/tela_detalhe.dart`). Na lista, a licença curta de
  todas as obras (CC0, CC BY 4.0 etc.), não só a de domínio público.
- [x] Nas CC BY e BY-SA, crédito, link da licença e aviso de que houve conversão
  de formato, também dentro do MusicXML (`<rights>`). A convertida de BY-SA
  continua BY-SA. Feito em 2026-12-19, em todas as peças (não só nas CC): o
  `ly2mxml` grava em `<identification>` a licença com o endereço
  (`rights type="license"`), o crédito (`rights type="attribution"`: quem
  digitou e a página da peça), `encoder`, `source` (edição impressa),
  `relation` (página da peça) e `miscellaneous-field` (`license`,
  `license-url`, `collection`, `collection-id`, `collection-url`, `typesetter`,
  `source`), mais um comentário no começo do arquivo. O Verovio **não desenha**
  `rights` nem `source`; só `<credit>`, e o app usa `footer: none`. A ficha da
  obra é que mostra a licença.
  `build_index.origem_mutopia` lê a licença (`mutopia.csv`, convertida para o
  código do índice) e o crédito (`rights type="attribution"` do MXL). Ainda não
  é chamada pelo `main`: as peças entram no índice com a tarefa 2.
- [x] Sobre: diz que a origem é o MuseScore (PDMX) e o Mutopia Project, e cita o
  Mutopia nos créditos (2026-12-20).

### 4. Publicar

- [x] Nova release de dados, `sample_fetch.py` e teste no celular com 5 peças.
  - [x] Release `dados-v2` (`mxl-000.zip`, `mid-000.zip`, `index.sqlite.gz`;
    texto em `docs/dados-v2.md`), 2026-12-21. O GitHub a marcou como "Latest"
    (`--latest=false` não surtiu efeito e a API também não desmarcou); não afeta
    o app, que lê o `manifest.json` do `main`.
  - [x] `sample_fetch.py` pela URL pública: 200 de 200 obras, MXL e MIDI.
  - [x] `manifest.json` do `main` aponta para `pdmx-v9-piano-2` (2026-12-21).
  - [x] APK novo (`app-arm64-v8a-release.apk`, 2026-12-20 22:54), assinado com a
    mesma chave da versão anterior (instala por cima, sem apagar os dados). Mandado
    para o celular pelo Hermes (`success: true`), **duas vezes** por engano (um
    comando repetido para ler o resultado); o mesmo arquivo.
  - [x] Teste no celular com 5 peças, feito pelo Maurício (2026-12-22: ele
    verificou várias partituras no aparelho e deu o item por testado):
    - Mutopia, domínio público: `mutopia-68` (Bach, Invention 15, nível 23);
    - Mutopia, CC BY 2.5: `mutopia-821` (Traditional, *Traditioner af Swenska
      Folk-Dansar*, nº 22, nível 11): conferir a licença e o crédito na ficha;
    - Mutopia, CC BY-SA 3.0: `mutopia-171` (Bach, Invention 9, nível 27): a
      ficha tem de dizer BY-SA;
    - PDMX, CC0: `QmT4D7BniXE3xPxEtxkD3Mqi3Dsg3U4oKxd2Tneu9DDeKR` (Doga,
      *GRAMOPHONE Waltz*, nível 30);
    - PDMX, CC0: `QmXuw2u2DPJ7XRBrBsCo1JREYy9LpKWeY1VURc9iDQTKnN` (ranger35,
      *needs a name*, nível 30).
    Para cada uma: baixar, abrir, ver a partitura e ouvir.
  - [x] Ajustes pedidos depois do primeiro teste (2026-12-21):
    - **Filtro por origem** (Todas, PDMX, Mutopia) na folha de filtros; vale para
      compositores, níveis, busca e listas, e conta como filtro ativo. Os botões
      Limpar e Pronto ficam fixos embaixo da folha, que rola só nos filtros.
    - **Pedal.** O agendador de som do `zywny-comum` nunca mandava o pedal de
      sustain ao motor (a trilha tinha os eventos; ninguém os usava). Passou a
      mandar o CC64 (apertar e soltar), inclusive ao começar no meio de um pedal,
      após um `seek` e na volta do loop. A mudança está em
      `../zywny-comum/packages/zywny_audio` (`score_audio_scheduler.dart`), com
      testes lá; **o build do app precisa desse `zywny-comum` atualizado**.
    - **Virada de página com animação enquanto toca.** A `ScoreView` não recebia
      a haste do player (`curtain:`), então a página trocava seca. Agora varre
      (como no zywny). As setas continuam virando sem animação.
    - Animação da virada de página e som do pedal: testados no aparelho pelo
      Maurício (2026-12-22).

## Decisões do Maurício

1. **Vale o esforço por até ~600 peças?** Recomendação: fazer a tarefa 1, que é
   barata, e decidir com o número na mão.
2. **Quais licenças?** **Todas** (decidido em 2026-12-20): domínio público, CC BY
   e CC BY-SA. A ficha mostra licença e crédito, e o MusicXML os leva embutidos.
3. **Licença do `ly2mxml`:** o repositório é público e não tem `LICENSE`.
   Sugestão: MIT, como este (D9). Não impede o uso aqui, já que nada dele vai no
   app.

## Peças de teclado que o filtro deixou de fora (2026-12-24)

`tool/mutopia.py lista` consulta só a listagem `Instrument=Piano` e exige o rótulo do
instrumento exato (`SOLO`). Ficaram de fora 42 peças de teclado solo (38 nem aparecem
na listagem "Piano"), mais 2 prelúdios de Alkan marcados "for Piano, Orgue". Rótulos:
"Harpsichord,Clavichord", "Harpsichord", "Pianoforte" e variações; a varredura consultou
"Piano", "Pianoforte", "Harpsichord", "Clavichord" e "Keyboard".

Conversão de teste das 44, numa pasta temporária: **36 peças (45 partituras) entram
como estão**: Goldberg (Ária e 26 variações; o catálogo não tinha nenhuma), Partita 4
(7), Froberger Suíte VII (4), BWV 903 (2), Alkan (2), BWV 910, Duetto II e Mozart K. 2
(este já está no PDMX). Não entram: Goldberg 16 (1 nota de 660 difere do MIDI),
Goldberg 26 (sai sem barras de compasso), Duettos I e IV (sai uma pauta vazia a mais),
Duetto III, BWV 854, Couperin (907) e Royer (erro de conversão). As variações 2 e 17 não
estão no Mutopia.

Fora do filtro, 71 das 598 peças da lista anterior falharam na conversão.

### Conversor corrigido (ly2mxml, correção 19; 2026-12-25)

Os problemas acima eram do `ly2mxml` e foram corrigidos (ver
`../ly2mxml/docs/planos/correcoes/19-acervo-de-teclado.md`). Rodando as mesmas 642 peças
antes e depois: 707 → 749 partituras batem com o MIDI, nenhuma piorou.

- Das 44 novas, **43 peças (60 partituras) passam pelo filtro de piano**; antes eram 45
  partituras. Só o Royer (1723) fica de fora (biblioteca própria do LilyPond 2.11).
- **26 partituras antigas também passam a entrar**, entre elas K. 545 (2.º movimento), o
  Noturno em mi menor de Chopin, os Prelúdios 9 e 23, o Impromptu D. 935 n.º 2 de Schubert
  e o 1.º movimento da Sonata 32 de Beethoven.

- [x] Decidir se entram: entram, na `dados-v8` (D25).
- [x] Corrigir o filtro e a consulta, converter, medir e nivelar. A consulta lê as
  listagens de piano, pianoforte, cravo, clavicórdio e "keyboard": 643 peças de teclado
  solo, 826 de 897 partituras batem com o MIDI, **789 passam pelo filtro de piano** (eram
  626 na v7). Os 7.425 arquivos já publicados não mudaram.

## Correção 20 do conversor (dados-v9, 2026-12-25)

O `convert-ly` troca `ly:make-moment` por `\musicLength`, que também muda a duração
corrente das notas seguintes; o `ly2mxml` passou a desfazer isso. Reconvertidas as 643
peças: as mesmas 826 partituras batem com o MIDI, e **só 5 mudaram** (BWV 903 e quatro
peças do método de Clementi). Como o MIDI de conferência sai do arquivo já convertido,
ele não acusava o erro.

Na BWV 903, agora com as durações certas, o atraso que o Verovio dá ao arpejo passa do
fim de uma nota curta, e ela fica sem tempo (no app soa curtíssima). O medidor
(`tool/medir`) passou a ler sem os arpejos quando isso acontece; o nível continua 82.
