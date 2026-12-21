# Passo 21 — Piloto: de MIDI de execução para partitura

**Estado: feito (2026-12-21), com uma tarefa não cumprida (a 6). Resultado: DESCARTAR
esta via (D19).** Depende da D18 (fontes CC BY-NC-SA aceitas
enquanto o app for gratuito e sem anúncios).

**Objetivo:** descobrir, com uma amostra pequena e com gabarito, se dá para
gerar de um MIDI de execução humana uma partitura boa o bastante para o app
(ver e ouvir no visualizador, nível de 1 a 100). O piloto **não publica nada**:
termina numa decisão de seguir ou descartar.

**Pré-requisitos:** D18; passos 07 e 08 (medir e nivelar) para o nível. Roda só
no PC, como os passos 06 a 10, e não atrasa o 18.

## Por que um piloto

O MIDI de execução não traz ritmo escrito, grafia das notas, vozes nem
compassos; converter é estimar. O MIDI gerado de partitura (Mutopia) já está na
grade e não precisa disso. Os acervos grandes de execução (MAESTRO, PianoCoRe)
têm o gabarito: **a partitura alinhada à execução**. Dá para converter a
execução e comparar com a partitura certa, nota por nota.

## Fontes do piloto

| Fonte | Papel | A conferir antes |
|---|---|---|
| **PianoCoRe-A** (Zenodo 19186016) | execução + partitura MXL alinhadas (1.591 partituras); serve de gabarito | licença exata (NC-SA ou BY, as fontes divergem) e obras em domínio público |
| **piano-midi.de** | MIDI sequenciado com cuidado, **sem partitura**; testa o caso real de uso | ler `piano-midi.de/copy.htm` (CC BY-SA?) |
| **ASAP** | gabarito extra, 222 partituras e 1.068 execuções | licença |

## Métodos comparados

| Método | Papel |
|---|---|
| `partitura` (grafia, tonalidade, vozes) + quantização simples por grade | linha de base |
| **PM2S** (rastreio de batidas, ISMIR 2022) | método acadêmico, com quantização e compasso |
| Transformer de quantização com batidas (2025) | só se houver código e pesos abertos |
| MuseScore na linha de comando | só como referência se estiver instalado; não faz parte da validação (o Maurício não abre no MuseScore) |

Saída de cada método: MusicXML, depois o mesmo caminho do app (Verovio, `medir`,
`nivelar`).

## Medidas (todas automáticas)

Por peça, contra a partitura de gabarito:

1. **Altura:** notas com a mesma altura e o mesmo início, em F1.
2. **Valor da nota:** acerto da duração escrita entre as notas já casadas.
3. **Compasso e fôrma:** fração de compassos com o mesmo número de tempos.
4. **Grafia:** Dó# contra Réb, na altura certa.
5. **Nível:** diferença entre o nível da partitura gerada e o da de gabarito
   (D16: só precisa estar perto).
6. **Renderiza:** o Verovio abre e desenha sem erro.

**Peça "boa" (a definir na tarefa 1, proposta):** altura F1 ≥ 0,98, valor da
nota ≥ 0,85, compassos ≥ 0,9, diferença de nível ≤ 5 e renderiza.

## Tarefas

- [x] 1. Ler as licenças de PianoCoRe, ASAP e piano-midi.de nas páginas
  originais; fixar o critério de "boa" acima; anotar tudo neste arquivo.
- [x] 2. Ambiente isolado (`venv`) com `partitura` e PM2S; nada instalado no
  sistema. Anotar versões.
- [x] 3. Amostra de **60 peças de piano** do PianoCoRe-A (variando compositor,
  época e dificuldade), baixadas em pasta nova e vazia, lidas só como dados.
- [x] 4. Escrever o conversor de cada método (MIDI → MXL) e rodar nas 60.
- [x] 5. Escrever o comparador com as seis medidas e rodar nos dois métodos.
  Testar o comparador antes com a própria partitura contra ela mesma (tem de
  dar 1,0).
- [x] 6. **(em parte)** O download automático foi recusado (418); os arquivos foram baixados à mão em 2026-12-21. Medido só se as notas caem na grade (abaixo); a conversão em partitura ainda não. Rodar 20 peças do piano-midi.de (sem gabarito): só as medidas 3, 4 e 6
  e o nível; ver 5 delas no app e anotar o que está errado.
- [x] 7. Tabela de resultados neste arquivo: fração de peças boas por método e
  por compositor; piores casos e causa provável (voz, tuplas, rubato).

## Critério de decisão

| Resultado | Decisão |
|---|---|
| ≥ 80% das 60 peças boas (o mesmo limite do passo 19) | seguir: novo passo para o acervo e o campo de licença no índice (D18) |
| 50 a 80% | seguir só com as peças boas, escolhidas por uma pontuação automática de confiança, e dizer isso na tela Sobre |
| < 50% | descartar a ideia; registrar na `DECISOES.md` |

## Riscos

- **Licença:** o PianoCoRe aparece como NC-SA e como BY em lugares diferentes;
  sem a tarefa 1 não se segue.
- **Gabarito não é a única partitura certa:** a mesma música tem várias grafias
  boas. As medidas 2 e 3 podem punir escolhas válidas; por isso o limite é 0,85.
- **Domínio público:** a licença do conjunto não vale para a obra. Só entram
  compositores mortos há mais de 70 anos (D14).
- **Peso:** modelos e dados ocupam GB; ficam fora do git (`dist/`).

## Resultado (2026-12-21)

**Licenças conferidas (tarefa 1):** PianoCoRe (Zenodo 19186016) e ASAP: CC BY-NC-SA 4.0
(a página do Zenodo confirma NC-SA; a versão "BY" do cabeçalho do artigo estava
errada). Pesos do PM2S (Zenodo 10520196): CC BY 4.0; código MIT. piano-midi.de:
"cc-by-sa Germany" (sem NC), segundo a nota de copyright (lida pelo Wayback
Machine, porque o site responde 418 a clientes automáticos).

**Montagem:** `venv` em `dist/piloto-midi/` (`partitura` 1.9.1, `torch` 2.16 CPU,
`music21`, `verovio`; PM2S clonado ao lado, com os 4 pesos). Código em
`tool/piloto_midi/` (`zip_http.py` lê arquivos do ZIP de 3,4 GB do Zenodo com
HTTP Range; `amostra.py`, `converter.py`, `avaliar.py` com testes,
`rodar.py`, `reavaliar.py`, `resumo.py`). Amostra: **60 peças de 58
compositores**, uma execução por obra, só "high quality", sem as transcrições do
Aria-MIDI (semente fixa).

**Como o gabarito é lido:** com as notas da execução e da partitura ordenadas por
(início, altura), a altura bate em 100% (`perf_idx` do `align.npz`). Cada nota
da execução recebe a posição e a duração certas em semínimas.

| Medida (60 peças) | Linha de base (grade 1/16, tempo fixo) | PM2S |
|---|---|---|
| Converteu | 60 | **41** (19 falhas dentro do próprio PM2S: 16 "Time value is not in the interval", 2 "Tempo is out of range", 1 `KeyError`) |
| Início das notas, F1 (mediana) | 0,019 | **0,045** |
| Início certo dentro da batida (mediana) | 0,49 | 0,55 |
| Duração certa (mediana) | 0,28 | 0,25 |
| Fôrma de compasso certa | 24 de 60 | 13 de 41 |
| Renderiza no Verovio | 60 de 60 | 41 de 41 |
| **Peças "boas"** (critério acima) | **0 de 60** | **0 de 60** |
| Início F1 ≥ 0,5 | 1 | 3 |

**Veredicto (< 50%): descartar esta via** (D19). Nenhuma das 60 peças chegou ao
critério, e o PM2S falha em 32% delas. As melhores (início F1 0,93 e 0,88) são
peças simples e regulares (uma abertura de ópera e uma marcha de Czerny).

**Por que isso importa:** o rastreador de batidas acerta as batidas (F1 de 0,4 a
0,85 nas 8 peças testadas), mas a quantização das figuras dentro e entre as
batidas não fecha, e o MusicXML que o `partitura` monta de um MIDI quantizado traz
semicolcheias, fusas, ligaduras e vozes em excesso: o próprio **gabarito** passado
pelo mesmo caminho dá nível 100 em 29 de 57 peças. A medida de nível não separa os
métodos por causa disso e **não vale como evidência** aqui.

**Limites deste piloto (não é a palavra final sobre o assunto):**
- Só um modelo foi testado (PM2S com os pesos publicados) e a linha de base é
  ingênua. O transformer de 2025 não foi testado (não há código nem pesos abertos
  que eu tenha achado). Modelos que escrevem MusicXML direto também não.
- O critério de "peça boa" é rígido (início exato a 0,05 semínima). Uma peça
  com poucos erros de ritmo ainda pode ser legível, mas nenhuma peça chegou perto.
- Não foi medida a grafia (Dó# contra Réb): os MIDIs de partitura do PianoCoRe
  não trazem a tonalidade.
- **Tarefa 6 não cumprida:** nenhum MIDI do piano-midi.de foi convertido. O site
  bloqueia clientes automáticos e eu não contornei o bloqueio. Se quiser testar
  esse acervo, baixe os arquivos à mão (a licença permite) e rode
  `converter.py` e `resumo.py` neles.
- Peças de gabarito com ritmo irregular (rubato forte) pesam mais nos erros.

## piano-midi.de: as notas estão na grade (2026-12-21)

669 arquivos baixados à mão (fora do projeto, em `~/dados/piano-midi.de/midis`);
os `*_format0.mid` são cópias em formato 0 e ficaram de fora: **340 peças**.
Medido com `tool/piloto_midi/grade.py`:

| Medida (340 peças) | Mediana | 10% piores |
|---|---|---|
| Inícios de nota em múltiplos de 1/24 de semínima | **99,4%** | 95,3% |
| Inícios em múltiplos de 1/12 | 97,9% | 85,5% |
| Fins de nota em múltiplos de 1/12 | 86,0% | 51,3% |
| Mudanças de andamento por arquivo | 672 | 200 |

- Todas têm fórmula de compasso, `ppq` 480 e, quase sempre, uma faixa por mão.
- **Não são execuções:** o rubato está nas centenas de mudanças de andamento, e as
  notas ficam na grade. É o caso do Mutopia, não o do PianoCoRe: a D19 não se
  aplica a elas.
- Os fins de nota fora da grade são articulação (staccato, legato encurtado); a
  conversão precisa arredondar as durações.
- **Falta:** converter em MusicXML legível (vozes, ligaduras, grafia) e conferir
  com um gabarito. O `partitura` sozinho gera notação carregada (o gabarito do
  PianoCoRe passado por ele deu nível 100 em metade das peças). Gabarito
  possível: as mesmas obras no PDMX ou no Mutopia.

## piano-midi.de pelo PM2S (2026-12-21)

340 peças, `tool/piloto_midi/rodar_pianomidi.py`. O gabarito é o próprio arquivo:
os ticks são a posição escrita e o mapa de andamento carrega o rubato; o PM2S só
vê os segundos. Mesmas medidas do piloto anterior.

**Conserto no PM2S (em `dist/piloto-midi/pm2s_src`, fora do git):** a primeira
passada falhou em 68% dos arquivos (`Time value is not in the interval`). Causa:
quando o rastreador põe uma batida exatamente em t = 0, o laço de batidas usava
`beats[i] > start_time` e deixava de gravar o tick 0; as notas antes da segunda
batida ficavam sem intervalo. Troquei por `>=` e usei busca binária (`bisect`)
no laço das notas. Depois do conserto, 335 de 340 convertem; as 5 que sobram dão
`Tempo is out of range`. **O mesmo defeito explica boa parte das 19 falhas do
piloto do PianoCoRe**, que não foi refeito com o conserto.

| Medida (335 peças que converteram) | 10% piores | Mediana | 75% | 90% |
|---|---|---|---|---|
| Início das notas, F1 | 0,03 | **0,47** | 0,87 | 0,99 |
| Início certo dentro da batida | 0,43 | 0,92 | 0,97 | 0,99 |
| Duração certa (nas notas com início certo) | 0,91 | 0,99 | 1,00 | 1,00 |

- Início F1 ≥ 0,98 em **43 peças (13%)**; ≥ 0,9 em 81 (24%); ≥ 0,5 em 161 (47%).
- Melhores (≈ 1,0): `muss_4`, `scn15_9`, `mz_545_2`, `chpn-p19`,
  `clementi_opus36_5_3`. Piores (< 0,01): Liszt (`liz_donjuan`,
  `liz_liebestraum`, `liz_rhap12`, `liz_rhap15`) e `chpn_op23`: rubato forte
  e texturas densas.
- Em 89 peças o PM2S contou a batida em outra unidade (escala ≠ 1: ele marca a
  colcheia ou a semínima pontuada); isso o ajuste de escala absorve.
- O compasso não foi medido: o MIDI de saída do PM2S não traz fórmula de compasso.

**Leitura:** muito melhor que no PianoCoRe (mediana 0,047 contra 0,47), porque
essas execuções são sequenciadas, e não tocadas. Mesmo assim só 13% das peças
chegam a F1 ≥ 0,98, abaixo do critério de 50%: **a decisão da D19 continua**.

**Mais importante:** estes arquivos **não precisam do PM2S**. Já trazem a posição
escrita nos ticks (99,4% na grade de 1/24 de semínima) e a fórmula de compasso.
Ler os ticks direto dá, por construção, o ritmo certo em todas as peças, e o
problema que resta é só a notação (vozes, ligaduras, grafia), como no Mutopia.
O PM2S só seria útil para um MIDI sem grade.

## piano-midi.de direto dos ticks (2026-12-21)

340 peças, sem PM2S: o ritmo é lido dos ticks do arquivo (`tool/piloto_midi/ticks.py`,
com `snap.py`). Dois conversores de MIDI para MusicXML, e o resultado é o
**inverso do esperado: as notas saem certas, a notação não**.

**Notas (fidelidade ao MIDI, altura + início + duração):**

| Conversor | Converteu | Início certo (mediana) | Início ≥ 0,99 | Duração ≥ 0,95 |
|---|---|---|---|---|
| music21 (`quantizePost`) | 340 | 0,62 | 38 | 42 |
| `partitura` | 340 | 0,988 | 163 | 242 |
| `partitura` com `snap.py` | 340 | 0,983 | — (277 ≥ 0,95) | 238 |

O music21 perde ou desloca a maioria das notas e fica de fora. O `snap.py`
arredonda início e fim das notas à grade mais grossa em que 97% dos inícios já
caem (116 peças em semicolcheia, 22 em tercina de semicolcheia, 56 em fusa, 45 em
tercina de colcheia, 101 em 1/24).

**Legibilidade (do XML), `partitura`:**

| | sem `snap` (mediana) | com `snap` (mediana) |
|---|---|---|
| Tercinas por peça | 198 | **19** |
| Figuras menores que semicolcheia | 88 | **16** |
| Vozes por pauta | 5 | 4 |

Só **34 de 340** peças ficam sem tercina, sem fusa e com no máximo 2 vozes por pauta.

**Defeitos vistos nas imagens (4 peças, Verovio) e no XML:**
- **Nenhuma das 340 tem uma única pausa.** O `partitura` não escreve pausas ao ler
  MIDI: compassos aparecem vazios, e a leitura fica impossível.
- A pauta da mão esquerda sai em clave de sol em 46 peças (de sol/sol), com
  linhas suplementares demais.
- A armadura de clave às vezes é absurda (6 a 7 sustenidos em `muss_4`).
- Sem barras de colcheia ligadas e com ligaduras de prolongamento dispensáveis.
- As vozes crescem por causa dos fins de nota que não se encontram (legato): 291
  das 340 peças têm mais de 2 vozes por pauta no resultado sem `snap`.

**Leitura:** ler os ticks resolve o ritmo, e é por isso que dá para usar esses
arquivos. Mas a notação gerada hoje não serve ao app: sem pausas, com clave e
armadura erradas. Nada disso é limite dos dados; é a camada de notação que falta.

**Para ficar utilizável** (não feito): (1) inserir pausas (preenchendo os
compassos) e juntar notas em acordes e vozes; (2) clave por tessitura de cada
pauta (fá abaixo do dó central); (3) armadura pela tonalidade (meta do MIDI, ou
estimada); (4) vozes por pauta, no máximo 2 (legato vira prolongamento, não
nova voz); (5) comparar com as mesmas obras já escritas no PDMX e no Mutopia.

## Como o MuseScore importa MIDI (2026-12-21)

Lido no código-fonte (`src/importexport/midi/internal/midiimport/` do repositório
`musescore/MuseScore`, GPL-3.0). **Só para entender o método**: não se copia
código dali (o projeto é MIT). A ordem das etapas em `convertMidi`:

1. **Notas curtas demais** são alongadas (`lengthenTooShortNotes`).
2. **Detecta execução humana** (`isHumanPerformance`): arredonda cada início à
   semicolcheia e conta quantos já caem na batida; se menos de **60%** batem, é
   execução. Só então usa o rastreador de batidas próprio e troca a grade para
   colcheia e o limite de vozes para 2. Para MIDI na grade (o nosso caso), isso
   fica desligado e vale o andamento e o compasso do arquivo.
3. **Junta as notas em acordes** (início parecido) e as alinha às batidas.
4. **Remove sobreposições** de notas da mesma voz (o legato que vira voz extra
   no `partitura`: aqui uma nota é encurtada até o início da próxima).
5. **Divide em mãos** (`LRHand`): só se a faixa tem um acorde com mais de uma
   oitava (e programa de piano de pauta dupla).
6. **Quantiza** (`quantizeChords`): a grade básica vem da preferência (colcheia
   ou semicolcheia). Por compasso, programação dinâmica escolhe o menor erro com
   preferência por posição métrica forte; **tercinas são detectadas por
   compasso** (`findAllTuplets`) e só entram quando o erro cai, em vez de a grade
   inteira virar 1/24. Os fins das notas também são quantizados e o legato
   curto é preservado.
7. **Simplifica durações** (`Simplify`): escolhe, para cada nota, o prolongamento
   que gera **menos símbolos** (evita 16/32 desnecessários).
8. **Separa vozes** (`separateVoices`): por compasso, quando um acorde tem notas
   de durações diferentes, divide em vozes **só se isso diminuir** o número de
   durações escritas; **no máximo 4 vozes** (2 se for execução); ordena as
   vozes por altura média.
9. **Cria pausas** onde há buraco (`fillGapWithRests`, com pausa de compasso
   inteiro quando cabe).
10. **Armadura** (`MidiKey::findKey`): para cada tonalidade possível, conta as
    **transições de semitom** entre acordes vizinhos (sensível e tônica caem em
    pares de notas específicos); vence a soma maior, e empata pela menor
    armadura. Usa a meta de armadura do arquivo se houver.
11. **Clave** (`MidiClef`): programação dinâmica por trecho entre sol e fá, com
    ponto de corte no dó central (60) ± 5 e **multa por troca de clave**; evita
    clave que quebra uma ligadura.

**O que isso explica no piloto:**

| Defeito nosso (`partitura`) | O que o MuseScore faz |
|---|---|
| Nenhuma pausa | Preenche todo buraco com pausas (etapa 9) |
| Muitas vozes (291 de 340 com mais de 2 por pauta) | Corta sobreposição de legato (4) e só abre voz se reduzir símbolos (8) |
| Tercinas e fusas em excesso | Grade básica fixa + tercinas só por compasso e quando valem a pena (6, 7) |
| Clave sol/sol em 46 peças | Clave por tessitura com multa de troca (11) |
| Armadura absurda (6 a 7 sustenidos) | Armadura pela soma de semitons (10) ou pela meta do arquivo |

**Consequência para a decisão:** o MuseScore usa as mesmas ideias que faltam à
camada de notação, e nenhuma é complexa. As quatro mais baratas (pausas, cortar
legato, clave por tessitura, armadura por semitons) cabem em um módulo Python
sobre os ticks. A quantização por compasso (6) só é necessária para MIDI de
execução, que a D19 descartou.
**Alternativa:** instalar o MuseScore e usar `mscore -o saida.musicxml entrada.mid`
(importa e exporta sem janela) como conversor; o resultado serve de linha de
comparação, mas a licença GPL e o peso da dependência pedem cuidado se for parte
do fluxo. O Maurício não valida pelo MuseScore (memória do projeto), mas isso
não impede usá-lo como ferramenta de conversão no PC.
