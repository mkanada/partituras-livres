# Decisões do projeto

Registro das decisões de arquitetura para transformar o navegador de
partituras em um app Android que qualquer pessoa possa usar para baixar
partituras **de piano** do PDMX no celular, com o nível de dificuldade de cada
uma (D11 a D13, 2026-12-17).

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

**A confirmar no passo 05/11:** que o download dos assets aceita `Range`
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
- **Em aberto (2026-12-17):** o nome talvez mude para "Partituras de Piano Livres".
  Decidir, com o identificador, antes do passo 12.

---

## D7 — Publicação: Google Play (2026-12-16)

**Decisão:** publicar na Google Play, com a conta pessoal existente.

**Consequência:** a conta foi criada depois de 13/11/2023, então a Google
exige um **teste fechado com pelo menos 12 testadores inscritos por 14 dias
seguidos** antes de liberar a produção. Os testadores devem ser recrutados
cedo (ver passo 18). Também é obrigatória uma política de privacidade.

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

## D11 — Só piano, conferido na partitura (2026-12-17)

**Decisão:** o app oferece só obras para piano (hinos a quatro vozes ficam
fora, ver D15): uma parte, duas pautas, com notas
na pauta 2. A coluna `tracks` do PDMX não basta, porque piano é o instrumento
padrão do MuseScore: das 183.767 obras marcadas como piano, só 18.025 passam.

---

## D12 — Nível de dificuldade igual ao do zywny-aprendizado (2026-12-17)

**Decisão:** cada obra recebe um nível de 1 a 100, avaliado da mesma forma que a
"Leitura à primeira vista" do zywny-aprendizado. O nível fica no índice e aparece
nas telas. **Os projetos são separados:** só a ferramenta que gera os dados, no
PC, usa o código de lá; o app não.

**Por quê:** a coluna `complexity` do PDMX só vai de 0 a 3, e cerca de 90% das
obras marcadas como piano têm 1.

---

## D13 — Nível por recursos e por carga, não por uma nota só (2026-12-17)

**Decisão:** o nível é o maior entre o piso dos recursos usados e o piso da
carga. O piloto mostrou que a nota única põe hinos simples no nível 99
(`plano/08-nivelar.md`).

---

## D14 — Revisão de direitos (2026-12-18: nada sai)

**Proposta (2026-12-17):** tirar obras de autores recentes, mesmo que marcadas
como domínio público por quem as enviou. D1 só garante que os metadados não se
contradizem: no censo há títulos de Maroon 5 e Lewis Capaldi, um risco num app
público na Play.

**Decisão (2026-12-18):** **não tirar nada.** As 5.623 obras de piano entram,
confiando no rótulo do PDMX (D1: domínio público ou CC0 declarado por quem
enviou). O autor sabe do risco de remoção na Play.

**O que se mediu antes da decisão:** a triagem por nomes (`tool/direitos.py`,
`dist/direitos.csv`) das 5.623 deu: domínio público 1.052 (19%), tradicional
142 (3%), "original" (quem enviou diz que compôs) 1.230 (22%), desconhecida 1.902
(34%), protegida 1.297 (23%: trilhas de jogo, filme e TV, pop, rock). É triagem
por nomes, com erros nos dois sentidos. Se vier um pedido de remoção, ela
mostra onde está o risco: tirar uma obra é refazer só as fatias e o índice
(passo 10) com a lista sem ela.

---

## D15 — Hinos a quatro vozes ficam fora (2026-12-17)

**Decisão:** o app não oferece hinos a quatro vozes (SATB escrito em duas pautas
de piano), mesmo que sejam tocáveis no teclado. Ficam fora da seleção pelo nome
da parte: `Grand Piano`, o nome que esse conjunto de hinos usa (passo 06).

**Por quê:** o D11 pede piano, e esses hinos são uns 60% das obras que
passavam pelos filtros de estrutura e de claves (10.019 de 16.420). Sem essa
regra, o catálogo seria principalmente hinos.

**Como foi medido:** em 50 obras com os títulos conferidos à mão, 30 de 31 hinos
tinham `Grand Piano`, e nenhuma das 19 obras de outro tipo tinha. Numa amostra
nova de 40 excluídas, 38 eram hinos. As 2 restantes eram um estudo de Czerny e
um cântico (falso positivo do estudo, que fica de fora). O hino nacional
austríaco é `Piano` e passa por esse filtro.

**Complemento (2026-12-17):** cantos e corais com outro nome de parte saem pelo
detector de escrita de piano (`tool/piano_style.py`), que lê só o MusicXML. Tira
mais 524 obras; ficam 5.623. Validação e limites em
`plano/06-selecionar-piano.md`.

## D16 — Nível: critério de aceitação e como mostrar (2026-12-18)

**Decisão:** o nível serve para dizer que a peça está **perto** do que o aluno
consegue tocar, não para acertar o número. A escala não precisa ter peça em
todo nível, e a peça pode ser um pouco mais fácil ou mais difícil que o nível da
escada do zywny.

- **Critério do passo 09:** na metade separada da referência, pelo menos 2/3 das
  peças a até 20 níveis do alvo, e no máximo 5% rotuladas mais fáceis do que
  são por mais de 20 níveis (o erro que frustra o aluno). Substitui "correlação
  0,8 e 80% a até 10 níveis", que o que se mede não alcança. Medido por
  `python3 tool/nivelar/calibrar.py --criterio`: 68,7% e 2,4% (passa). O
  critério foi escolhido depois de ver o resultado; a conferência do autor
  (abaixo) é a prova independente.
- **O app mostra o número exato** (1 a 100).
- **Sem confiança:** a "confiança baixa" não prevê o erro (a até 20 níveis: 66%
  nas de confiança alta, 71% nas de baixa). Não vai para o índice nem para o app.
- **Conferência do autor** (página do passo 09, 5 peças por faixa de 10
  níveis): antes de publicar (passo 18), não antes do passo 10. Se ela mostrar
  erro, recalcula-se o nível e refaz-se só o índice.

**Por quê:** quando o nível erra, quase sempre diz que a peça é mais difícil do
que é (29% mais de 20 níveis acima, 2% mais de 20 abaixo). O aluno às vezes
deixa de ver uma peça que tocaria, mas quase nunca recebe uma que não consegue.

---

## D17 — Usar a renderização e o som do zywny-comum (2026-12-18)

**Decisão:** o app reutiliza a infraestrutura de **renderização de partitura e
de áudio** do `zywny-comum` (`score_bridge`, `lib/render`, `zywny_audio`,
widgets comuns) para ver e ouvir as obras (passo 16b). A independência do zywny
vale para **contas e serviços**: o app não envia partituras a conta de aluno ou
de professor do zywny-aluno, nem usa login ou nuvem deles. O nível continua
vindo da referência do zywny-aprendizado só como critério (D12), sem dependência
de código.

**Resolvido no passo 16b (2026-12-18):**

- **Como chega a quem clonar:** por caminho (`../zywny-comum`,
  `../verovio_flutter_bridge`), como o `zywny-musicas`. O `zywny-comum` **não** foi
  tornado público; o build exige os repositórios lado a lado (README e
  `tool/preparar_visualizador.sh`). Tornar público e usar dependência por git
  continua possível e fica para quando o app for publicado (passo 18).
- **Licenças, citadas na tela Sobre:** Verovio 6.4.1 em LGPL-3.0 (a `.so` é
  carregada dinamicamente); `zywny-comum` em BSD 2 cláusulas (compatível com o
  MIT); SoundFont TimGM6mb em **GPL-2.0**, que está em `app/assets/soundfonts/`.
  **Em aberto:** uma SoundFont GPL-2 dentro de um app MIT distribuído na Play
  precisa de uma conferência jurídica antes do passo 18 (ou de trocar por uma
  SoundFont de licença mais leve).
- **Puxado por carona:** o `zywny_auth` (dependência do `zywny-comum`) traz os
  plugins do Firebase para o APK, sem configuração. O app não os usa; antes da
  Play, conferir que nada inicializa esses plugins (ou separar o pacote).

## D18 — Aceitar fontes CC BY-NC-SA, só se o app seguir gratuito (2026-12-21)

**Decisão do Maurício:** podem entrar obras (MIDI e partituras geradas) de
fontes sob CC BY-NC-SA, como MAESTRO e PianoCoRe. O app **não terá anúncios nem
cobrará pelas partituras**.

- **Isto amplia a D1**, que só admitia `no_license_conflict`. A D1 continua
  valendo para o PDMX.
- **NC:** vale enquanto o app for gratuito e sem anúncios. Se isso mudar
  (anúncio, versão paga, venda do app), as obras NC-SA têm de sair do acervo.
- **SA:** as partituras geradas a partir delas são obras derivadas e saem em
  CC BY-NC-SA, com atribuição. Não podem ir misturadas, como se fossem CC0, no
  mesmo pacote do PDMX: precisam de marca de licença própria no índice, para o
  app poder separá-las (e retirá-las) e mostrar a licença de cada obra.
- O código continua MIT (D9); só os dados dessas fontes têm a licença NC-SA.
- **A conferir antes de usar:** a licença exata de cada fonte na página
  original (o PianoCoRe apareceu como NC-SA e como BY em lugares diferentes) e
  se as obras estão em domínio público. Também a regra da Google Play sobre
  conteúdo NC.
- Ainda não há passo no plano; o próximo é um piloto de MIDI para partitura.

---

## D19 — Não gerar partituras a partir de MIDI de execução (2026-12-21)

O piloto do passo 21 (60 peças do PianoCoRe-A, com gabarito) deu **0 peças
boas de 60** na linha de base e no PM2S, e o PM2S falhou em 32% delas. Com os
métodos abertos de hoje, a partitura saída de um MIDI de execução não serve ao
app. **Fica de fora do acervo**; a D18 continua valendo para o caso de uma fonte
NC-SA trazer a partitura pronta (MusicXML), não MIDI de execução.

- Detalhes, números e limites: `docs/plano/21-piloto-midi-partitura.md`.
- Reabrir só se houver um modelo MIDI para MusicXML com código e pesos abertos
  que supere o critério do passo 21 numa amostra nova.
- MIDI de partitura (como o do Mutopia, já na grade) não é afetado.

---

## D20 — Piano-midi.de entra como fonte, convertida por nós (2026-12-22)

Os MIDIs do piano-midi.de (Bernd Krueger, **CC BY-SA 3.0 DE**) têm 99,4% dos
inícios na grade de 1/24 de semínima, com o rubato no mapa de andamento: dá para
gerar partitura direto dos ticks, sem modelo (a D19 não se aplica; ela vale para
MIDI de execução). O conversor está em `tool/midi_partitura.py`, a admissão em
`tool/pianomidi.py` (id `pm-<nome>`, licença `cc-by-sa-3.0-de`, fonte `piano-midi.de`).

- **Admitidas: 271 peças** (de 335 convertidas). Ficam fora: mais de 1000 fusas
  (43, execução humana), duplicatas `*_format*`, `bk_xmas*` e régua/fidelidade < 0,95.
- **Qualidade medida:** fidelidade mediana 0,987 (p10 0,964); compassos, clave,
  armadura e vozes ≤ 2 certos em 332/332. **Limites:** fusas e tercinas altas
  (188 e 207 por peça), notas iguais à partitura real 0,96 em 24 obras, títulos
  tirados do nome do arquivo, nível com confiança baixa (sem andamento escrito).
- **CC BY-SA:** a SA exige que a partitura derivada siga CC BY-SA; o app cita
  Bernd Krueger e o piano-midi.de na tela Sobre e avisa que a partitura é gerada.
- Plano e números: `docs/plano/22-midi-como-fonte/`.

---

## D21 — Instituto Chopin entra como fonte, convertida por nós (2026-12-22)

O Instituto Fryderyk Chopin publica em Humdrum, com **CC BY 4.0**, as primeiras
edições de Chopin (chopinscores.org) e música polonesa (polishscores.org). A
conversão para MusicXML e a admissão estão em `tool/nifc.py` (ids `nifc-ch-*` e
`nifc-pl-*`, licença `cc-by-4.0`, fonte `Chopin Institute`).

- **Admitidas: 901 obras** de 1.162 convertidas: 182 de Chopin e 719 polonesas.
  Fica **uma edição por obra** (237 eram outras edições). Fora: 15 que não
  converteram, 4 com poucas notas na pauta de baixo, 3 por fidelidade, 1 com duas
  partes e 1 que derruba o Verovio. Obras com orquestra, trio ou dois pianos não
  entram.
- **71 já existem em outra fonte** (69 de Chopin): entram com `is_dedup = 0`. São
  830 obras novas no catálogo.
- **Fidelidade:** as notas do MusicXML são comparadas compasso a compasso com as do
  Humdrum; exige alturas ≥ 0,98 e ritmo ≥ 0,95 (medianas 1,0). Todas as admitidas
  abrem e são desenhadas na `libverovio.so` do app sem quebra
  (`tool/verovio_seguro.py`).
- **Limites:** 26 obras ficam sem nível (o medidor não as leu), como 153 do PDMX;
  o nível tem confiança baixa em 846; o desenho foi comparado a olho só em algumas
  peças; o rótulo do RISM às vezes é de outra peça, e nesse caso o título vem do
  número da peça no opus.
- **CC BY:** a ficha da obra e a tela Sobre citam o Instituto, o endereço de origem
  e que houve conversão.
- Dados: `docs/dados-v5.md`.

---

## D22 — Staccato: tocado pelo app e escrito nas partituras de MIDI (2026-12-22)

- **Tocar:** o MIDI do Verovio dá à nota com ponto a duração inteira. O app encurta só
  o som (`app/lib/viewer/articulacao.dart`): ponto 1/2, staccatissimo 1/4, ponto com
  tenuto 3/4, nunca menos de 50 ms. O destaque na partitura segue a duração escrita.
  Nota ligada a outra e ornamento ficam como estão. Vale para todas as fontes.
- **Mutopia:** a conversão do LilyPond já trazia o staccato (212 de 212 peças cuja fonte
  o tem). A Sonatina Op. 36 n.º 1 (804) não tem nenhum na fonte; nada foi inventado.
- **piano-midi.de:** nota curta seguida de silêncio na mesma mão vira figura cheia com
  ponto (`_destacar`, em `tool/midi_partitura.py`), só nos compassos em que isso não
  aumenta o número de notas e pausas. A régua do plano 22 continua medindo a versão com
  as durações do MIDI (`<arquivo>.mxl`); o catálogo leva a `pm-<arquivo>.mxl`, com os
  mesmos ataques e alturas, o que o lote confere peça a peça.
- **Notas perdidas na conversão:** o music21 fundia três tercinas iguais quando uma só nota
  do acorde estava ligada, e 10 das 332 peças perdiam ataques (5 delas publicadas desde o
  `dados-v4`). Corrigido em `_elemento`: os ataques das 332 conferem com os do MIDI. Com
  isso a admissão passa de 271 para **275** (entram a Patética, 2.º mov., e a Sonata D960
  de Schubert, 1.º mov.; no `dados-v7`, Chopin op. 28 n.º 12 e Rachmaninoff op. 23 n.º 2).
- **Níveis:** 258 das 271 ficam com o mesmo; 13 mudam, quase todas para baixo, porque saem
  fusas que não existiam (Sonatina Op. 36 n.º 1, 3.º mov.: de 53 para 11).
- **`dados-v6` saiu sem o staccato:** `build_shards.py` empacotou o `<arquivo>.mxl` da régua
  em vez do `pm-<arquivo>.mxl`. Corrigido para o `dados-v7`; `pianomidi.py conferir` agora
  compara cada MXL empacotado com o convertido, byte a byte. A conversão também ficou
  reprodutível (sem data nem id sorteado): sem isso, o CRC mudaria à toa e o app baixaria
  de novo peças iguais (D23).
- **Id das obras:** o app liga o arquivo baixado à obra pelo `id` do índice. Obra nova no
  meio da lista deslocava os ids de 967 obras; `build_index.py --ids <index.sqlite da
  última release>` mantém os publicados e dá número novo só às obras novas. Use sempre
  ao preparar uma release.
- **Como a regra foi escolhida:** comparação com a partitura real em 27 peças. Figuras
  iguais às da real na Sonatina Op. 36 n.º 1: de 0,86, 0,78 e 0,89 para 0,95, 0,96 e
  0,99. **Limite:** em três das 27 piora até 0,02 (semicolcheia que era mesmo
  semicolcheia).

---

## D23 — Partitura baixada se atualiza sozinha (2026-12-23)

- **Versão:** cada arquivo tem a sua, o CRC-32, que já estava no índice (`mxl_crc`,
  `mid_crc`) e na fila de downloads do app. Uma correção muda só o CRC das peças
  corrigidas; não há número de versão para manter à mão, nem mudança no índice.
- **Quando checar (2026-12-25):** cada vez que se entra no app — ao abrir do zero e ao
  voltar a ele — o app baixa o `manifest.json`; se o índice mudou, baixa o novo em segundo
  plano e troca o catálogo com o app aberto. O Android mantém o app vivo por dias, e checar
  só ao abrir deixava o índice velho. Sem rede, segue com o que tem. O GitHub guarda o
  `manifest.json` por 5 minutos: uma release nova leva até isso para aparecer.
- **Atualizar:** depois de checar o catálogo, o app compara os dois e baixa de
  novo só o que mudou (`FilaDownload.atualizarSalvos`), no app e na pasta pública, e
  avisa quantas partituras trocou. A versão antiga vale até a nova chegar inteira; sem
  rede, tenta na próxima entrada no app. Uma edição feita à mão no arquivo da pasta pública
  se perde quando aquela peça é corrigida.
- **Catálogo com conexão própria** (`singleInstance: false`, 2026-12-24): no celular a
  primeira troca não funcionou, porque o sqflite devolvia a conexão do índice antigo, e
  fechar o antigo fechava o novo.
- **Depende do id estável** (`build_index.py --ids`, D22). O app ainda confere o hash no
  nome do arquivo antes de trocar.
- **Nome do arquivo:** fora do PDMX leva o identificador inteiro. Com só 8 letras, 168
  obras (30 grupos, quase todas do Mutopia) dividiam o nome e uma sobrescrevia a outra;
  as já baixadas assim são baixadas de novo, cada uma no seu arquivo.

## D24 — Métodos de piano, com aba própria (2026-12-24)

- **Método** é um livro didático completo, com as peças em ordem de lição. Na varredura
  das listagens de teclado do Mutopia (828 peças) só há um de piano: Clementi, *Art of
  Playing on the Piano Forte*, op. 42 (peça 1938, CC BY-SA 4.0). O tratado de Couperin é
  de cravo, e as coleções didáticas (Burgmüller, Czerny, Schumann) estão incompletas.
- **O que entra:** as 50 lições (77 peças). A parte teórica do começo (texto, escalas e
  exemplos de dedilhado numa pauta só) fica de fora.
- **No app:** aba "Métodos", que lista os livros; dentro, as peças na ordem do livro, com
  o número da lição. Os filtros não valem ali: um método se segue inteiro. As peças
  também aparecem na busca, nos compositores e nos níveis, e a ficha diz a lição.
- **Nível:** o de sempre, por peça. Não cresce junto com a lição (a lição 1 tem uma peça
  46 e outra 11), por isso a ordem é a do livro.
- **Dados:** colunas `method`, `lesson` e `method_pos` (esquema 4); o app continua
  abrindo o índice antigo, sem métodos. A posição no `tool/metodos/*.csv` define o id da
  peça: não reordene depois de publicar.
- **Abas:** com 5, o rótulo da primeira é "Autores" ("Compositores" quebrava em 360 dp);
  o título da tela não mudou. Deitado, a barra lateral ocupa a altura toda.

---

## D25 — Peças de cravo e clavicórdio entram (2026-12-25)

- **Decisão:** do Mutopia entra o teclado solo, e não só o que está marcado como piano:
  as listagens de piano, pianoforte, cravo, clavicórdio e "keyboard" (órgão, só junto de
  um desses). São peças de Bach, Couperin, Scarlatti etc. que se estudam no piano.
- O crivo continua o de D11: uma parte, duas pautas, com notas na pauta 2.
- **Por quê:** o site tem uma listagem por instrumento, e o que era só para cravo não
  aparecia na de piano (44 peças ficavam de fora).

---

## D26 — Botão "Compartilhar" para mandar o MusicXML (2026-12-25)

- **Onde:** na ficha da obra (uma peça), na tela do método ("Compartilhar método",
  todas as peças) e na barra de seleção das listas (as marcadas).
- **Só com o que está no aparelho (2026-12-25, pedido do Maurício depois de testar):** o
  botão aparece quando o MXL de tudo o que vai sair já foi baixado. Na tela do método,
  enquanto falta alguma peça, o lugar dele é de "Baixar método".
- **O que sai:** só o MXL, com o tipo `application/vnd.recordare.musicxml`, pelo
  "Compartilhar" do Android.
- **Quem recebe:** o Zywny Professor (`zywny-aprendizado`, commit `691e21e`) guarda o que
  chega em "Minhas músicas"; qualquer outro app que abra MusicXML também aparece na lista.
  Continua valendo a D17: o app não fala com contas nem serviços do zywny.
- **Limite:** "Minhas músicas" ordena do jeito dela; a ordem das lições não é levada.

---

## D27 — O app não baixa MIDI (2026-12-25)

- **Decisão do Maurício:** "o MIDI não faz sentido para nós". Saíram o botão "Baixar
  MIDI" e a escolha de formato da barra de seleção; todo download é só do MXL. Isto muda
  a D2, que oferecia os dois.
- **O que fica:** os dados publicados e o índice continuam com o MIDI (não se refez
  release por isso), e o "Tocar" nunca usou o arquivo baixado (o Verovio gera o MIDI do
  MXL). Um MIDI baixado por uma versão anterior continua na aba Baixados até ser apagado,
  mas não marca a obra como baixada e não vai no "Compartilhar" quando há o MXL.

---

## D28 — Nota errada se corrige numa lista, conferida à mão (2026-12-25)

- **Caso:** a Sonatina op. 36 nº 1 de Clementi do PDMX (obra 2335, que se chamava
  "6 Sonatas Op. 2") tinha Fá em vez de Fá♯ na mão esquerda do compasso 9, duas vezes. O
  Mutopia e o piano-midi.de trazem Fá♯.
- **Como:** `tool/correcoes.csv`, uma linha por correção (nota ou nome da obra), com o
  motivo. O `build_shards.py` e o `build_index.py` aplicam; se a fonte não tiver o valor
  esperado, a montagem para. O original não é alterado.
- **Quem já baixou** recebe a corrigida sozinho (D23): só o CRC daquela peça muda.
- **Descartado:** editor no app (corrigiria só um aparelho, e a D23 apagaria a edição) e
  correção automática por votação (a diferença pode ser de edição ou de arranjo; várias
  cópias podem repetir o mesmo erro). A comparação só aponta suspeitas.
- **Limite:** o MIDI da release, que o app não baixa (D27), continua com a nota errada.

---

## D29 — O app mostra partituras semelhantes (2026-12-25)

- **Pedido do Maurício:** uma ferramenta dentro do app que identifique partituras
  semelhantes. Fica na ficha da obra, com a porcentagem em comum; tocar abre a outra.
- **Pelas notas, não pelo título:** compara trechos de 8 intervalos da nota mais aguda, o
  que acha a mesma música noutro tom, com nome errado ou com as repetições por extenso.
  Regras e limites em `tool/semelhantes.py`.
- **Calculado no PC, lido no app:** o celular só tem as partituras já baixadas; comparar
  com o acervo pediria baixar os 93 MB. Os pares vão na tabela `similar` do índice (esquema
  5), que ficou 28 KB maior comprimido. App antigo ignora a tabela; app novo com índice
  antigo não mostra a seção.
- **Medido:** 1.878 pares; 1.280 das 7.588 obras têm semelhante, no máximo 23.
- **Limites:** peça muito curta não entra; olha só a melodia, então um arranjo fácil pode
  aparecer junto do original, e a porcentagem não diz quem está certo.

---

## D30 — Andamento do usuário, em batidas por minuto (2026-12-26)

- **Pedido do Maurício:** mudar o andamento na tela da partitura, não em porcentagem,
  gravar no celular e exportar a música com ele. Substitui o menu de 0,5× a 1,25×.
- **Na figura da partitura:** ♩. = 60 aparece assim, não como ♩ = 90; sem marca, em
  semínimas (o Verovio toca a 120). Mudanças no meio da música acompanham na proporção.
- **Gravar é um botão:** mudar vale na hora, mas só fica para a próxima vez se gravado.
  Um por partitura, nas preferências do app, pelo nome do arquivo.
- **Exportar** é "Compartilhar" e "Abrir com": sai uma cópia temporária do MXL com
  `<sound tempo>` e `<per-minute>` reescritos (ou uma marca nova no início, se não havia).
- **O arquivo baixado não muda**, nem a cópia em Download: a D23 compara e troca o arquivo.
- **Medido:** 190 obras do acervo exportadas a 70% e reabertas no Verovio: todas no
  andamento certo.
- **Limite:** andamento escrito só como texto ("Allegro (♩ = 120)") continua com o número antigo.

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
