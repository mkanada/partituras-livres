# 07 - Lote de 335 peças e admissão

## Objetivo

Converter as 335 peças, aplicar os critérios da régua uma a uma e gravar só as aprovadas
em `dist/pianomidi/` com um CSV, no mesmo estilo do Mutopia.

## Antes de começar

- Passos 05 e 06 prontos.
- Os MIDIs em `~/dados/piano-midi.de/midis` (335: sem `_format0` e sem `bk_xmas*`).

## Arquivos

- `tool/pianomidi.py` (criar): `lista`, `converter`, `admitir` (subcomandos, como o `tool/mutopia.py`).
- `tool/test_pianomidi.py` (criar).
- `tool/pianomidi_compositores.csv` (criar): `prefixo,compositor` (Chopin: `chpn`, `chp`; Beethoven: `beethoven`, `appass`, `elise`, `mond`, `pathetique`, `waldstein`; etc., pela tabela do investigador em `docs/plano/22-midi-como-fonte/00-objetivo.md`).
- `docs/plano/22-midi-como-fonte/07-lote-e-admissao.md` (editar): critério 2 para 333 e limite de compassos removido, conforme a Decisão do arquiteto após a parada no 07.

## O que fazer

1. `pianomidi.py lista --src ~/dados/piano-midi.de/midis --out dist/pianomidi`: grava
   `dist/pianomidi/lista.csv` com `arquivo,compositor,titulo`. O título é o nome do arquivo
   sem extensão com `_`/`-` trocados por espaço e a primeira letra de cada palavra em
   maiúscula (`chpn-p19` → "Chpn P19"); coluna `titulo` completa: `"<compositor> — <nome humanizado>"`.
   Ignora `*_format*.mid` e `bk_xmas*`.
2. `converter`: usa `midi_partitura.converter` em todas, 4 processos (`multiprocessing`),
   retomável, e grava em `dist/pianomidi/mxl/<id>.mxl` e `dist/pianomidi/mxl/<arquivo>.mxl` (este, para regua/medir.py), `dist/pianomidi/mid/<arquivo>.mid`
   (cópia do MIDI original) e `dist/pianomidi/_resultado.csv` com o dict de cada uma.
3. `admitir`: aplica os critérios (os mesmos de `regua/medir.py`, importados dele): peça
   entra se `compassos_fechados`, `clave_ok`, `armadura_igual_meta`, `vozes_max_2` e
   fidelidade ≥ 0,95. Grava `dist/pianomidi.csv`: `id,arquivo,titulo,compositor,compassos,notas,licenca,fonte,url,atribuicao`, com
   `licenca=cc-by-sa-3.0-de`, `fonte=piano-midi.de`, `url=http://www.piano-midi.de/`,
   `atribuicao="Bernd Krueger, piano-midi.de, CC BY-SA 3.0 DE. Partitura gerada automaticamente do MIDI."`.
   Quem não entra recebe o motivo em `_resultado.csv`.
4. `id` = `pm-` + nome do arquivo sem extensão (ex.: `pm-chpn-p19`).

## Armadilhas

- Só piano de 2 pautas: peças com 3+ faixas (bach_846 com "Fuga 1…4") entram só se
  o conversor as reduz a 2 mãos sem perder notas (fidelidade ≥ 0,95).
- Sem limite de compassos nesta fonte (decisão do arquiteto após a parada no 07): só peça sem compasso sai.
- Não use o nome da pasta do site: a pasta `xmas` (`bk_xmas*`) fica de fora.

## Critérios

| # | Comando | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `cd tool && ../dist/piloto-midi/venv/bin/python -m unittest test_pianomidi -v` | passam, ≥ 6 | falha |
| 2 | `dist/piloto-midi/venv/bin/python tool/pianomidi.py lista --src /home/mauricio/dados/piano-midi.de/midis --out dist/pianomidi && wc -l dist/pianomidi/lista.csv` | `333` (332 + cabeçalho; decisão do arquiteto após a parada no 07) | falha |
| 3 | `dist/piloto-midi/venv/bin/python tool/pianomidi.py converter --out dist/pianomidi && dist/piloto-midi/venv/bin/python tool/pianomidi.py admitir --out dist/pianomidi && wc -l dist/pianomidi.csv` | ≥ 236 (70% de 335 + cabeçalho) | falha |
| 4 | `dist/piloto-midi/venv/bin/python docs/plano/22-midi-como-fonte/regua/medir.py` | `aceitas` ≥ 70% de 335; `convertidas` ≥ 330 | falha |
| 5 | `just testes-tool` | passa | falha |

## Efeito na régua

- Muda: todos os campos (primeira medida completa).
- Não pode piorar: `fidelidade_mediana`.

## Decisão do arquiteto (após a parada no 06)

- Os 24 pares de `tool/pianomidi_pares.csv` dão `pares_notas_iguais_mediana` 0,9588 pelo `regua/medir.py`
  e 0,9067 pelo comparador (que alinha pelo início do primeiro compasso). A meta 0,98 pode ser alta
  demais, porque a partitura real e a MIDI têm edições diferentes. Neste passo, esse campo é indicador:
  relate os dois números e as 3 piores obras; só bloqueie se a mediana ficar abaixo de 0,90.
- Excluir da admissão peças com mais de 1000 fusas (execução humana, ex.: rav_ondi).
- Mozart K.331 fica fora (não está no índice); registre em estado.md.

## Decisão do arquiteto (após a parada no 07)

1. Tire o limite de 4 a 200 compassos nesta fonte (peças longas valem; mantenha só "mais de 0
   compassos"). Mantenha o corte de mais de 1000 fusas e o de fidelidade/régua < 0,95.
   Esperado: ~270 admitidas, critério 3 (≥ 236) passa.
2. Aplique o filtro `*_format*.mid` do passo (exclui todas, inclusive `_format4`, `_format5` e `scn68_12_format`).
   Recontando, o critério 2 passa a ser: linhas = 335 menos `bk_xmas*` + cabeçalho; ajuste o valor esperado
   no plano e anote no estado.md.
3. O conversor deve gravar `<id>.mxl` (id `pm-<nome>`), e o `regua/medir.py` e o comparador
   devem achar o XML por esse nome; se eles só leem pelo nome do MIDI, grave os dois nomes na pasta
   de trabalho (sem mexer em `regua/`, que é protegida).
4. `god` = Godowsky: ok.

## Decisão final do arquiteto (após a 3ª tentativa)

O 07 é aprovado. Convertidas, clave, armadura, vozes e aceitas caem 3 porque o filtro `*_format*`
tirou 3 peças de propósito: não é piora. Mozart K.331 (mz_331_2 e _3) entra, pois a observação
"fora" era só sobre os pares. O corte de mais de 1000 fusas fica como regra de admissão
(execução humana, D19); fusas continuam indicador na régua, não na admissão.
