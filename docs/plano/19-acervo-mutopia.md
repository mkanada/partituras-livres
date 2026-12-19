# Passo 19 — Acervo do Mutopia (LilyPond → MusicXML)

**Estado: proposta (2026-12-18).** Nada foi decidido nem implementado.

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

**Não medido:** a taxa de acerto em peças novas. É a tarefa 1 e decide o resto.

### Limites conhecidos do conversor

Ligadura de expressão entre pautas não é desenhada; tremolo sai como notas
simples; `\afterGrace` é aproximada; feixes manuais são recalculados. Não afetam
as notas, só a notação.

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

- [ ] Converter as 598 e anotar por peça: converteu, bateu com o MIDI, avisos.
- [ ] **Isolar a conversão.** Um `.ly` é código: o LilyPond executa o Scheme
  que vier nele. Rodar sem rede e com o disco só para leitura (`bwrap`), fora a
  pasta de saída. Uma busca por texto não achou comandos de sistema nas 598,
  mas isso não substitui o isolamento.
- [ ] **Seguir se** pelo menos 80% converterem com todas as notas iguais às do
  MIDI. Abaixo disso, corrigir no `ly2mxml` as causas mais comuns e repetir.
- [ ] Conferir à vista 20 sorteadas (`scripts/conferir.py`, LilyPond ao lado do
  Verovio): o MIDI não pega erro de notação.

### 2. Trazer para os dados (`tool/`)

- [ ] `tool/mutopia.py`: baixa do site a lista e os fontes, chama o `ly2mxml` e
  grava `dist/mutopia/` (`.mxl`, `.mid`) e `mutopia.csv`. **Só entra a
  partitura que bate inteira com o MIDI.**
- [ ] Identificador estável: `mutopia-<id>`, com `-<n>` se houver várias
  partituras. Tirar as de quatro mãos.
- [ ] Repetir os filtros com uma regra de claves menos rígida **só para esta
  fonte**, em que o instrumento é declarado. Não afrouxar para o PDMX: lá a
  regra também tira hinos (D15).
- [ ] Medir e nivelar com `tool/medir` e `tool/nivelar`, sem mudança.
- [ ] `build_shards.py` e `build_index.py` aceitam uma segunda fonte (hoje só
  leem o `PDMX.csv` e recusam hash de fora dele).
- [ ] Marcar como duplicata a peça que já existe, por compositor e opus/catálogo.

### 3. Licença e crédito (índice e app)

- [ ] Colunas `source`, `source_url` e `attribution` em `works`;
  `schema_version` 3. Conferir que o app atual ignora as colunas novas; se não,
  usar `min_app_version`.
- [ ] Na ficha da obra: licença por extenso, quem digitou e link da peça. Hoje
  `tela_detalhe.dart` só traduz `publicdomain` e mostra o resto como código.
- [ ] Nas CC BY e BY-SA, crédito, link da licença e aviso de que houve conversão
  de formato, também dentro do MusicXML (`<rights>`). A convertida de BY-SA
  continua BY-SA.
- [ ] Sobre: hoje diz que as partituras vêm do MuseScore; citar o Mutopia.

### 4. Publicar

- [ ] Nova release de dados, `sample_fetch.py` e teste no celular com 5 peças.

## Decisões do Maurício

1. **Vale o esforço por até ~600 peças?** Recomendação: fazer a tarefa 1, que é
   barata, e decidir com o número na mão.
2. **Quais licenças?** Recomendação: começar pelas 386 em domínio público. As
   CC BY e BY-SA entram quando a ficha mostrar o crédito. Hoje o catálogo só tem
   CC0 e domínio público.
3. **Licença do `ly2mxml`:** o repositório é público e não tem `LICENSE`.
   Sugestão: MIT, como este (D9). Não impede o uso aqui, já que nada dele vai no
   app.
