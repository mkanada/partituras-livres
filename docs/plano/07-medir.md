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

- [ ] 97% ou mais das obras medidas. **Não atingido: 5.438 de 5.623 (96,7%).**
  Faltam 17 obras para 97%. No piloto (50 obras): 47 (94%).

## Resultado (2026-12-17)

- Tempo: 3.882 s (~65 min), um processo, 0,69 s por obra em média.
- Erros: 185.

| Erro | Obras | O que é |
|---|---|---|
| "o timemap não tem o compasso N" | 62 | Obras com casas de volta (`ending`): o Verovio não traz um compasso no timemap, e o `readMusic` recusa (faltar um compasso no meio é erro). |
| "fórmula de compasso ilegível" ou "o compasso N não tem fórmula" | 89 | A fórmula desenhada não é lida (ou não aparece) no compasso 0 ou 1: anacruse e obras sem fórmula escrita no começo. |
| "o Verovio não deu o tempo ou a altura de …" | 32 | Nota sem altura no timemap (caso isolado: compasso 122 de uma obra). |
| "O Verovio não carregou a música" | 2 | O Verovio recusa o MusicXML sem log. |

- Andamento: 3.507 `escrito` e 1.931 `padrao` (34%). **Nas obras `padrao`, o
  `notas_s`, o `salto` e os segundos da janela não valem.** O passo 08 tem de
  tratá-las à parte (usar o nível sem a velocidade, ou marcar como não medido).
- Compassos fora da peça tocada (`nao_tocados`): 4 obras.
- Pontuação máxima por obra: mediana 19,1; percentil 90: 36,8.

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

## Formato da linha (`dist/medidas.jsonl`)

`hash`, `ok`; quando `ok`: `compassos`, `nao_tocados`, `notas`, `segundos`,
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
