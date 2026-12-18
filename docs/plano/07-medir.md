# Passo 07 — Medir cada música

**Objetivo:** `dist/medidas.jsonl`, uma linha por música, com o que ela exige.

**Como:** o zywny-aprendizado já lê MusicXML com o Verovio
(`readMusic`, em `lib/music_reading/music_verovio.dart`) e tem a fórmula da
leitura (`SightDifficulty`, em `lib/sight_reading/sight_difficulty.dart`). A
ferramenta usa os dois, por dependência de caminho (D12). O app não depende do
zywny.

## Tarefas

- [x] Ferramenta Dart de linha de comando que percorre `dist/piano.csv`:
  `tool/medir/bin/medir_piano.dart`. O `tool/extrai_xml.py` descompacta o XML
  de cada obra antes (`dist/medir/musicxml/`). `sight_music_estimate.dart` não
  é importado (puxa o Flutter).
- [x] Para cada janela de 8 compassos (1–8, 9–16…, a última pode ser curta): os
  12 componentes do `SightDifficulty`, com a pontuação dele (`sightWeights`
  do próprio zywny). Os máximos da peça inteira não entram.
- [x] Recursos da música, pelo nome de `SightFeature`, com os compassos (base 1):
  o que a `MusicPiece` deixa medir (ver "Limites"). Figuras, armadura, fórmulas
  e extensão de cada mão também saem.
- [x] Andamento marcado como `escrito` (há `<tempo mm=…>` no MEI que o Verovio
  dá) ou `padrao` (o Verovio usa 120).
- [x] Erros por obra, na mesma linha do JSONL (`"ok": false`); a passada segue
  e é retomável (as obras já medidas não são feitas de novo).

## Pronto quando

- [x] 97% ou mais das obras medidas. **5.470 de 5.623 (97,3%)**, depois de
  assumir 4/4 nas obras sem fórmula (ver "Segunda passada").

## Resultado (2026-12-17)

- Primeira passada: 3.882 s (~65 min), um processo, 0,69 s por obra. 5.438
  medidas (96,7%) e 185 erros.
- **Segunda passada (assumir 4/4):** das 185 obras com erro, 34 não tinham
  nenhum `<time>` no MusicXML e 32 passaram a medir com 4/4 (`"formula_padrao":
  "4/4"` na linha). As outras 2 falham de novo (ver abaixo). Só as 34 foram
  refeitas; as 5.589 já medidas ficam como estão.
- Erros restantes, 153 obras:

| Erro | Obras | O que é |
|---|---|---|
| "o timemap não tem o compasso N" | 64 | Obras com casas de volta (`ending`): o Verovio não traz um compasso no timemap, e o `readMusic` recusa (faltar um compasso no meio é erro). |
| "fórmula de compasso ilegível" | 45 | A fórmula existe no MusicXML, mas o Verovio não a desenha de um jeito que o `readMusic` leia. Não foi assumido 4/4: a fórmula está escrita. |
| "o Verovio não deu o tempo ou a altura de …" | 32 | Nota sem altura no timemap. |
| "o compasso N não tem fórmula" (com `<time>` no MusicXML) | 10 | A fórmula está escrita em outro compasso, e o Verovio não a desenha no começo. Não foi assumido 4/4 por isso. |
| "O Verovio não carregou a música" | 2 | O Verovio recusa o MusicXML sem log. |

- Andamento: 3.517 `escrito` e 1.953 `padrao` (35%). **Nas obras `padrao`, o
  `notas_s`, o `salto` e os segundos da janela não valem.** O passo 08 tem de
  tratá-las à parte (usar o nível sem a velocidade, ou marcar como não medido).
- Compassos fora da peça tocada (`nao_tocados`): 4 obras.
- As 32 obras com 4/4 assumido têm pontuação máxima mediana de 40,9, bem acima
  da mediana geral (19,1). Não investiguei a causa; podem ser partituras densas
  que não têm fórmula por descuido de quem as escreveu.
- Pontuação máxima por obra, no conjunto todo: mediana 19,1; percentil 90: 36,8.

## Limites

- **Erros são do medidor.** As 185 obras são recusadas pelo `readMusic` do
  zywny, não pelo código deste passo. Corrigir é mudança no zywny-aprendizado
  (casas de volta no timemap, fórmula ausente). Não foi feito aqui.
- **Recursos não medidos** (a `MusicPiece` não traz): dinâmica, pedal,
  articulação, tom menor, clave no meio da peça, cruzamento de mãos, arpejo
  largo, salto rápido, 2 contra 3 e 3 contra 4 entre as mãos. Não são zero.
- **Armadura inicial:** os acidentes são contados contra a armadura do começo;
  trocas de armadura contam em `trocas_armadura`.
- **Quiálteras:** a proporção sai da figura e da duração (tercina é 2/3). Outras
  proporções saem como `irregularTuplet`, sem o número.
- **Pontuação:** é a do `SightDifficulty` aplicada à música, não calibrada contra
  o nível de leitura (isso é o passo 08 e o 09).

## Atualização do passo 09

Cada janela passou a ter também `salto_p90`, `salto_p75` e `salto_p50` nos
`componentes` (percentis das taxas de salto; o `salto` continua o máximo). As
5.470 obras foram medidas de novo (60 min). Nada mais mudou.

## Formato da linha (`dist/medidas.jsonl`)

`hash`, `ok`; quando `ok`: `formula_padrao` (só se a obra foi medida com 4/4
assumido), `compassos`, `nao_tocados`, `notas`, `segundos`,
`andamento` (`escrito`|`padrao`), `bpm`, `armadura`, `trocas_armadura`,
`formulas`, `figuras` (`"8."` = pontuada, `"8t"` = quiáltera), `extensao`
(`pauta1`, `pauta2`: [mais grave, mais aguda] em MIDI), `recursos` (nome →
compassos base 1), `janelas` (`de`, `ate`, `componentes`, `pontos`) e
`pontos_max`. Quando não `ok`: `erro`.

## Como rodar

```
python3 tool/extrai_xml.py --out dist/          # uma vez: dist/medir/musicxml/
cd tool/medir && dart pub get                    # uma vez
cd tool/medir && dart run bin/medir_piano.dart   # grava ../../dist/medidas.jsonl
cd tool/medir && dart test                       # testes das regras
```

O Verovio é o checkout ao lado (`../verovio_flutter_bridge`, com
`bindings/dart/libverovio.so` e `verovio/data`). O zywny-aprendizado também
é preciso, ao lado, para o medidor.
