# Passo 03 — Gerar as fatias ZIP (`tool/build_shards.py`)

**Objetivo:** transformar `mxl.tar.gz` e `mid.tar.gz` em poucos ZIPs sem
compressão, nos quais cada arquivo pode ser lido isoladamente por posição
de bytes (D3).

**Pré-requisitos:** passo 02.

## Comportamento do script

Uso: `python3 tool/build_shards.py --src ~/dados/pdmx --out dist/ --shard-mb 200`

1. Ler o `PDMX.csv` e montar o conjunto de caminhos permitidos:
   linhas com `subset:no_license_conflict == True` (D1). Para cada uma,
   guardar o hash (`Qm...`) e os caminhos `mxl` e `mid` (sem o `./`).
2. Percorrer cada `.tar.gz` **uma única vez** em modo streaming
   (`tarfile.open(mode="r|gz")`). Para cada membro cujo caminho esteja no
   conjunto:
   - ler os bytes;
   - gravar na fatia atual com `zipfile.ZIP_STORED`, nome interno
     `<hash>.mxl` (ou `.mid`);
   - quando a fatia passar de `--shard-mb`, fechar e abrir a próxima
     (`mxl-000.zip`, `mxl-001.zip`, …; nomes sem pastas, porque assets de
     release do GitHub não têm pastas — D4).
3. Depois de fechar cada fatia, reabri-la e, para cada entrada, calcular a
   **posição do dado**:
   `data_offset = header_offset + 30 + len(nome no cabeçalho local) + len(extra local)`
   (ler o cabeçalho local de 30 bytes; não confiar no "extra" do diretório
   central, que pode diferir).
4. Gravar `dist/entries.csv` com:
   `hash, kind (mxl|mid), shard, data_offset, size, crc32`.
5. Imprimir resumo: obras no filtro, arquivos encontrados por tipo,
   ausentes (caminho no CSV mas não no tar), tamanho de cada fatia.

## Cuidados

- Manter cada fatia com < 65.535 entradas e < 4 GB, para não precisar de
  ZIP64 (com média ~8 KB por MXL, 200 MB ≈ 25 mil entradas: ok).
- Os ~42 arquivos corrompidos do PDMX não têm MXL/MIDI: contá-los como
  ausentes, sem erro.
- Determinismo: ordenar a saída pela ordem do tar, para que reexecutar
  gere as mesmas fatias.
- Escrever em `dist/` (fora do git, passo 01).

## Testes (`tool/test_build_shards.py`, pytest)

- Tar.gz sintético com 3 arquivos + CSV com 2 permitidos → 2 entradas.
- Para cada entrada: ler `size` bytes a partir de `data_offset` no arquivo
  da fatia e conferir o CRC32 com `zlib.crc32`.
- Troca de fatia ao estourar `--shard-mb` (usar limite pequeno no teste).

## Pronto quando

- `dist/mxl-*.zip`, `dist/mid-*.zip` e `dist/entries.csv` gerados.
- Para 1.000 entradas aleatórias, leitura por posição confere o CRC32.
- Volumes reais anotados em `00-visao-geral.md` (substituir as estimativas).
