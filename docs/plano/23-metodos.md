# Passo 23 — Métodos de piano

**Estado: app e dados prontos no PC; falta publicar a `dados-v8`.** Decisão: D24.

## Levantamento (2026-12-24)

Nas listagens de teclado do Mutopia (828 peças) há um só método completo de piano:
Clementi, *Art of Playing on the Piano Forte*, op. 42 (peça 1938, CC BY-SA 4.0, digitado
por Javier Ruiz-Alma). Coleções didáticas incompletas: Burgmüller op. 100 (18 de 25),
Czerny op. 821 (19 de 160) e op. 840 (10 de 50), Schumann op. 68 (20 de 43).

## Feito

- [x] `tool/metodos.py` e `tool/metodos/clementi-op42.csv`: 77 peças em 50 lições, um
  `.ly` por peça, com os `\include` juntados num arquivo (o ly2mxml não os resolve
  aninhados) e um remendo para uma função de Scheme que o LilyPond 2.24 removeu.
- [x] `tool/mutopia.py`, `mutopia_piano.py` e `build_index.py` (esquema 4,
  `pdmx-v9-piano-8`).
- [x] Conversão: 74 das 77 batem com o MIDI; 3 aceitas à mão (`L27-haydn`, 172 de 173
  notas; `L28-haydn`, todas as notas, 8 durações de 106 ticks em vez de 96; `L33-handel`,
  318 de 319). Dedilhados preservados.
- [x] App: aba "Métodos", tela do método, lição na linha e na ficha.
- [x] Testes (`tool/test_metodos.py`, `app/test/metodos_test.dart`) e capturas.
- [x] `dist/dados-v8` montada com os ids da v7 (7.588 obras, 163 novas).

## Falta

- [x] Publicar a release `dados-v8`, escrever `docs/dados-v8.md` e apontar o
  `manifest.json` da raiz para ela.
- [ ] Instalar no celular e conferir o método com os dados publicados (no emulador,
  2026-12-25: a lição 1 baixa da release e abre com o dedilhado).

## Limites conhecidos

- A parte teórica (escalas e exemplos de dedilhado) não entra.
- O arco sobre um par de dedos ("4‿5") sai como "4 5".
- À vista, contra o livro, só foram conferidas peças das lições 1 e 7 e a Gavotta de
  Otho; as outras têm só a conferência do MIDI.
- `mutopia-1938-38` (Prelude in E minor) fica sem nível: a medição falha no compasso 7.

## Como refazer os dados

```bash
python3 tool/mutopia.py lista
python3 tool/mutopia.py baixar --licenca tudo --ids 1938
python3 tool/mutopia.py converter --licenca tudo --ids 1938 --refazer
python3 tool/mutopia_piano.py --out dist/
# depois: medir, nivelar, build_shards e build_index (passos 07, 08 e 10)
```
