# Passo 24 — Correções e partituras semelhantes

**Estado: dados publicados (`dados-v10`); falta conferir no celular.** Decisões: D28 e D29.

- [x] `tool/correcoes.csv` e `tool/correcoes.py`: Fá♯ do compasso 9 da Sonatina op. 36 nº 1
  de Clementi e o nome da obra.
- [x] `tool/semelhantes.py` e a tabela `similar` do índice (esquema 5).
- [x] Seção "Partituras semelhantes" na ficha da obra (`app/lib/ui/bloco_semelhantes.dart`).
- [x] `dist/dados-v10` montada com os ids da v9: das 15.176 entradas das fatias, só o MXL da
  sonatina mudou. O nível dela, medido de novo, continua 23.
- [x] Publicar a release `dados-v10` e apontar o `manifest.json` para ela (2026-12-26).
- [ ] Conferir no celular, com o app novo.

## Como refazer os dados

```bash
python3 tool/build_shards.py --src ~/dados/pdmx --out dist/dados-v10 \
    --lista dist/piano.csv --mutopia dist --pianomidi dist --nifc dist
python3 tool/semelhantes.py --out dist/dados-v10
python3 tool/build_index.py --src ~/dados/pdmx --out dist/dados-v10 \
    --lista dist/piano.csv --niveis dist/niveis-v9.jsonl \
    --escada dist/nivelar/escada.json --mutopia dist --pianomidi dist --nifc dist \
    --ids dist/dados-v9/index.sqlite --semelhantes dist/dados-v10/semelhantes.csv \
    --base-url https://github.com/mkanada/partituras-livres/releases/download/dados-v10/
```

## Ideias que ficaram para depois

- Mostrar em que compassos duas semelhantes diferem, para achar notas suspeitas. Num
  protótipo, 87 obras do PDMX tinham nota com duas ou mais versões contra e nenhuma a favor.
- MIDIs do IMSLP como mais um voto: baixar à mão, porque o `robots.txt` deles não permite
  o download por script.
