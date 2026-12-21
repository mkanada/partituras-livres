# 05 - Escrever o MusicXML (e o MXL)

## Objetivo

`converter(mid, saida)` grava o `.musicxml` e o `.mxl` de uma peça com pausas,
claves, armadura, vozes, ligaduras e tercinas. É a primeira vez que a régua mede o
resultado real.

## Antes de começar

- Passos 01 a 04 prontos: `python -m unittest test_midi_partitura` passa.
- Régua do preparador em `docs/plano/22-midi-como-fonte/regua/`.

## Arquivos

- `tool/midi_partitura.py` (alterar): `para_musicxml(partitura) -> music21.Score`,
  `converter(entrada, saida_dir) -> dict` e a CLI (`--midi ARQ|--src PASTA --out PASTA`).
- `tool/test_midi_partitura.py` (alterar).

## O que fazer

1. Montar `music21.stream.Score` com 2 `Part` (nome "Piano right"/"Piano left" ou
   "Mão direita"/"Mão esquerda": use "Piano" e a divisão em 2 pautas via `PartStaff`
   e `StaffGroup`, como o PDMX faz). Em cada `Measure`: `Clef`, `KeySignature`,
   `TimeSignature` quando mudam, `Voice` 1 e, se houver, 2, com `Note`/`Chord`/`Rest`.
2. Tercinas e figuras: a duração já está encaixada (passo 02); atribua `Duration`
   direto; deixe o `makeNotation` partir notas que cruzam a barra (ligaduras) e
   agrupar tercinas 3:2. **Sem** `quantizePost` nem `quantize`.
3. Depois do `makeNotation`: renumerar as vozes 1..n em cada compasso (o music21 grava a
   voz 0 e o Verovio descarta as pausas: `Layer 0 cannot be found`). Pausas de
   preenchimento saem com `print-object="no"`: troque no XML escrito (texto) para pausas
   visíveis; não confie em `score.recurse()` para achá-las.
4. Gravar `<nome>.musicxml` e `<nome>.mxl` (`score.write('musicxml')` e zip com
   `META-INF/container.xml`; a leitura do app e do Verovio aceita o MXL).
5. `converter` devolve um dict com: `notas_midi`, `notas_xml`, `segundos`, `tamanho_kb`,
   `grade`, `vozes_max`. Erro não derruba o lote: devolve `{'erro': ...}`.

## Armadilhas

- Exemplo mínimo provado (20 linhas) em `/tmp/claude-1000/-home-mauricio-IdeaProjects-musescore-browser/6d074898-c3ad-4586-a91f-257ea3b6b491/scratchpad/prova1/exemplo_minimo.py` e conversor de 4 peças em `.../prova1/gera3.py`. Se a pasta não existir, ignore.
- Média de 1,9 s por peça; as grandes (alb_esp3, liz_*) levam mais de 10 s.
- Compasso cuja soma de figuras ultrapassa a fórmula por erro de arredondamento:
  o `makeNotation` o parte; confira com a régua (`compassos_fechados`).

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_midi_partitura -v` | passam todos, ≥ 6 testes novos | falha |
| 2 | `dist/piloto-midi/venv/bin/python tool/midi_partitura.py --midi /home/mauricio/dados/piano-midi.de/midis/muss_4.mid --out /tmp/claude-1000/p22 && dist/piloto-midi/venv/bin/python -c "import verovio,sys; t=verovio.toolkit(); print(t.loadFile('/tmp/claude-1000/p22/muss_4.musicxml'), t.getPageCount())"` | `True` e ≥ 1 página | falha |
| 3 | `grep -c '<rest' /tmp/claude-1000/p22/muss_4.musicxml` | ≥ 20 (hoje: 0) | falha |
| 4 | `dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py --xml /tmp/claude-1000/p22 --so-estas muss_4` | `compassos_fechados=1`, `clave_ok=1`, `armadura_igual_meta=1` | falha |
| 5 | `just testes-tool` | passa | falha |

## Efeito na régua

- Muda: `compassos_fechados`, `clave_ok`, `armadura_igual_meta`, `vozes_max_2` (de 0 / medir / medir / 72 para o valor da peça).
- Não pode piorar: `fidelidade_mediana`.

## Nota (arquiteto, após a parada)

A régua piora neste passo (fidelidade 0,909, fusas e tercinas altas): é esperado e o passo 05b
corrige. Os critérios técnicos do passo (1 a 5) passaram. O medidor deste passo NÃO para
por causa dos campos fidelidade, fusas e tercinas; só confere que compassos_fechados,
clave_ok e vozes_max_2 subiram.
