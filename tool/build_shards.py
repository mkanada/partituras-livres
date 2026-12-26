#!/usr/bin/env python3
"""Passo 03: reempacota MXL e MIDI do PDMX em fatias ZIP sem compressão.

Uso:
    python3 tool/build_shards.py --src ~/dados/pdmx --out dist/ --shard-mb 200 \
        [--lista dist/piano.csv]

--src  pasta com PDMX.csv, mxl.tar.gz e mid.tar.gz (passo 02)
--out  pasta de saída (fora do git, ver .gitignore)
--lista  CSV com a coluna `hash`: só essas obras (passo 10, as de piano do
         passo 06). Toda obra da lista tem de estar no filtro D1.
--pianomidi  pasta dist/ com pianomidi.csv e pianomidi/mxl|mid (passo 09):
         as peças do piano-midi.de entram nas mesmas fatias, como pm-*.
--nifc   pasta dist/ com nifc.csv e nifc/mxl|mid (tool/nifc.py, D21): as do
         Instituto Chopin, como nifc-*.

As notas de tool/correcoes.csv (D28) são corrigidas no MXL ao gravar.

Saída:
    mxl-000.zip, mxl-001.zip, ...  fatias de MusicXML; dentro, <hash>.mxl
    mid-000.zip, ...               fatias de MIDI;     dentro, <hash>.mid
    entries.csv                    hash,kind,shard,data_offset,size,crc32

Cada entrada é gravada com ZIP_STORED, então os bytes do arquivo ficam
contíguos a partir de data_offset (D3). crc32 é o CRC-32 do zlib, sem sinal,
em decimal.

Regras:
- Só obras com subset:no_license_conflict == True (D1).
- Obra sem caminho ("NA" no CSV) não tem arquivo: é contada à parte, sem erro.
- Cada tar.gz é lido uma só vez, em streaming. A ordem das fatias segue a
  ordem do tar, e as datas dos ZIPs são fixas: reexecutar gera os mesmos bytes.
- Uma fatia fecha antes de passar de --shard-mb (MiB) ou de MAX_ENTRIES
  entradas (abaixo de 65.535, então sem ZIP64). Um arquivo maior que o
  limite fica sozinho na fatia, e ela passa do limite.
"""

from __future__ import annotations

import argparse
import csv
import io
import shutil
import struct
import sys
import tarfile
import zipfile
from dataclasses import dataclass, field
from pathlib import Path

import correcoes

KINDS = ("mxl", "mid")
NA = "NA"
MAX_ENTRIES = 65_000  # abaixo de 65.535: não precisa de ZIP64
ZIP_DATE = (1980, 1, 1, 0, 0, 0)  # data fixa: saída determinística
EOCD_SIZE = 22  # fim do diretório central, sem comentário
LOCAL_FIXED = 30  # cabeçalho local de ZIP, antes do nome
CENTRAL_FIXED = 46  # entrada do diretório central, antes do nome
LOCAL_HEADER = struct.Struct("<4sHHHHHIIIHH")
COPY_BUF = 1 << 20


@dataclass
class Selecao:
    obras: int = 0
    # {kind: {caminho_no_tar: hash}}, sem o "./" inicial
    caminhos: dict[str, dict[str, str]] = field(
        default_factory=lambda: {k: {} for k in KINDS}
    )
    # {kind: obras sem arquivo (NA)}
    sem_caminho: dict[str, int] = field(default_factory=lambda: {k: 0 for k in KINDS})


@dataclass
class Tipo:
    kind: str
    linhas: list[tuple]  # (hash, kind, shard, data_offset, size, crc32)
    fatias: list[str]  # nomes dos arquivos de fatia, em ordem
    encontrados: int
    ausentes: list[str]  # no CSV, mas não no tar


def _sem_ponto(caminho: str) -> str:
    return caminho[2:] if caminho.startswith("./") else caminho


def ler_lista(caminho: Path) -> set[str]:
    """Os hashes da coluna `hash` de um CSV (ex.: dist/piano.csv)."""
    with open(caminho, newline="", encoding="utf-8") as f:
        leitor = csv.DictReader(f)
        if "hash" not in (leitor.fieldnames or []):
            raise ValueError(f"{caminho} não tem a coluna hash")
        return {linha["hash"] for linha in leitor if linha["hash"]}


def ler_selecao(csv_path: Path, lista: set[str] | None = None) -> Selecao:
    """Lê o PDMX.csv e devolve as obras permitidas (D1) e seus caminhos.

    Com [lista], só as obras dela; uma obra da lista fora do filtro D1 é erro.
    """
    sel = Selecao()
    hashes: set[str] = set()
    csv.field_size_limit(2**31 - 1)
    with open(csv_path, newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha["subset:no_license_conflict"] != "True":
                continue
            sel.obras += 1
            h = Path(linha["path"]).stem
            if not h:
                raise ValueError(f"caminho sem hash no CSV: {linha['path']!r}")
            if lista is not None and h not in lista:
                sel.obras -= 1
                continue
            if h in hashes:
                raise ValueError(f"hash repetido no CSV: {h}")
            hashes.add(h)
            for kind in KINDS:
                caminho = linha[kind]
                if caminho in ("", NA):
                    sel.sem_caminho[kind] += 1
                    continue
                sel.caminhos[kind][_sem_ponto(caminho)] = h
    if lista is not None and lista - hashes:
        fora = sorted(lista - hashes)
        raise ValueError(
            f"{len(fora)} obras da lista fora do filtro D1, ex.: {fora[0]}"
        )
    return sel


class _Fatias:
    """Grava entradas em fatias sequenciais: <kind>-000.zip, <kind>-001.zip, ..."""

    def __init__(self, kind: str, out_dir: Path, limite: int, max_entries: int):
        self.kind = kind
        self.out_dir = out_dir
        self.limite = limite
        self.max_entries = max_entries
        self.nomes: list[str] = []
        self._zf: zipfile.ZipFile | None = None
        self._usado = 0
        self._n = 0

    def _abrir(self) -> None:
        nome = f"{self.kind}-{len(self.nomes):03d}.zip"
        self.nomes.append(nome)
        self._zf = zipfile.ZipFile(
            self.out_dir / nome, "w", compression=zipfile.ZIP_STORED
        )
        self._usado = EOCD_SIZE
        self._n = 0

    def _fechar(self) -> None:
        if self._zf is not None:
            self._zf.close()
            self._zf = None

    def escrever(self, nome: str, origem, tamanho: int) -> None:
        # Peso estimado da entrada: cabeçalho local + diretório central (o nome
        # aparece nos dois) + dados. Assim a fatia não passa do limite.
        peso = tamanho + LOCAL_FIXED + CENTRAL_FIXED + 2 * len(nome.encode("ascii"))
        trocar = self._zf is None or (
            self._n > 0
            and (self._usado + peso > self.limite or self._n >= self.max_entries)
        )
        if trocar:
            self._fechar()
            self._abrir()
        info = zipfile.ZipInfo(nome, date_time=ZIP_DATE)
        info.compress_type = zipfile.ZIP_STORED
        info.file_size = tamanho
        with self._zf.open(info, "w") as destino:
            shutil.copyfileobj(origem, destino, COPY_BUF)
        if info.file_size != tamanho:
            raise RuntimeError(
                f"{nome}: gravados {info.file_size} bytes, esperado {tamanho}"
            )
        self._usado += peso
        self._n += 1

    def fechar(self) -> None:
        self._fechar()


def _offset_dos_dados(fp, info: zipfile.ZipInfo) -> int:
    """Posição do primeiro byte do dado, lida do cabeçalho local da entrada."""
    fp.seek(info.header_offset)
    cabecalho = fp.read(LOCAL_FIXED)
    if len(cabecalho) != LOCAL_FIXED:
        raise ValueError(f"cabeçalho local truncado em {info.filename}")
    assinatura, _, _, compressao, _, _, _, _, _, n, m = LOCAL_HEADER.unpack(cabecalho)
    if assinatura != b"PK\x03\x04":
        raise ValueError(f"cabeçalho local inválido em {info.filename}")
    if compressao != zipfile.ZIP_STORED:
        raise ValueError(f"{info.filename} não está sem compressão")
    if fp.read(n) != info.filename.encode("ascii"):
        raise ValueError(f"nome local diferente do diretório central: {info.filename}")
    return info.header_offset + LOCAL_FIXED + n + m


def _indexar_fatia(caminho: Path, kind: str) -> list[tuple]:
    linhas = []
    with open(caminho, "rb") as fp, zipfile.ZipFile(fp) as zf:
        for info in zf.infolist():
            h = info.filename.rsplit(".", 1)[0]
            linhas.append(
                (
                    h,
                    kind,
                    caminho.name,
                    _offset_dos_dados(fp, info),
                    info.file_size,
                    info.CRC,
                )
            )
    return linhas


def gravar_tipo(
    kind: str,
    tar_path: Path,
    esperados: dict[str, str],
    out_dir: Path,
    limite: int,
    max_entries: int = MAX_ENTRIES,
    extras: dict[str, Path] | None = None,
    correcoes_mxl: dict[str, list[correcoes.Correcao]] | None = None,
) -> Tipo:
    """Lê o tar uma vez e grava as entradas esperadas em fatias de `kind`.

    `extras` ({id: arquivo}): outra fonte (Mutopia, passo 19), gravada depois do
    tar, nas mesmas fatias, como `<id>.<kind>`.
    `correcoes_mxl` ({hash: correções}, D28) só vale para o MXL."""
    corrigir = (correcoes_mxl or {}) if kind == "mxl" else {}

    def escrever(ident: str, origem, tamanho: int) -> None:
        if ident in corrigir:
            dados = correcoes.corrigir_mxl(origem.read(), corrigir[ident])
            origem, tamanho = io.BytesIO(dados), len(dados)
        fatias.escrever(f"{ident}.{kind}", origem, tamanho)

    fatias = _Fatias(kind, out_dir, limite, max_entries)
    vistos: set[str] = set()
    with tarfile.open(tar_path, mode="r|gz") as tar:
        for membro in tar:
            if not membro.isreg():
                continue
            nome = _sem_ponto(membro.name)
            h = esperados.get(nome)
            if h is None or nome in vistos:
                continue
            vistos.add(nome)
            with tar.extractfile(membro) as origem:
                escrever(h, origem, membro.size)
    do_tar = len(vistos)
    for ident, caminho in sorted((extras or {}).items()):
        if ident in vistos or ident in esperados.values():
            raise ValueError(f"identificador do Mutopia repete um hash do PDMX: {ident}")
        with open(caminho, "rb") as origem:
            escrever(ident, origem, caminho.stat().st_size)
        vistos.add(ident)
    fatias.fechar()
    linhas: list[tuple] = []
    for nome_fatia in fatias.nomes:
        linhas += _indexar_fatia(out_dir / nome_fatia, kind)
    return Tipo(
        kind=kind,
        linhas=linhas,
        fatias=fatias.nomes,
        encontrados=do_tar,
        ausentes=sorted(n for n in esperados if n not in vistos),
    )


def ler_mutopia(pasta: Path) -> dict[str, dict[str, Path]]:
    """{kind: {id: arquivo}} das peças de `pasta/mutopia-piano.csv`; falta de arquivo é erro."""
    extras: dict[str, dict[str, Path]] = {kind: {} for kind in KINDS}
    for ident in sorted(ler_lista(pasta / "mutopia-piano.csv")):
        for kind in KINDS:
            caminho = pasta / "mutopia" / f"{ident}.{kind}"
            if not caminho.is_file():
                raise ValueError(f"falta {caminho}")
            extras[kind][ident] = caminho
    return extras


def _ler_extras(pasta: Path, fonte: str, colunas: dict[str, str]) -> dict[str, dict[str, Path]]:
    """{kind: {id: arquivo}} das peças de `pasta/<fonte>.csv`: o arquivo é
    `pasta/<fonte>/<kind>/<coluna do kind>.<kind>`; falta de arquivo ou id repetido é erro."""
    extras: dict[str, dict[str, Path]] = {kind: {} for kind in KINDS}
    with open(pasta / f"{fonte}.csv", newline="", encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            for kind in KINDS:
                ident = linha["id"]
                if ident in extras[kind]:
                    raise ValueError(f"id repetido no {fonte}.csv: {ident}")
                caminho = pasta / fonte / kind / f"{linha[colunas[kind]]}.{kind}"
                if not caminho.is_file():
                    raise ValueError(f"falta {caminho}")
                extras[kind][ident] = caminho
    return extras


def ler_pianomidi(pasta: Path) -> dict[str, dict[str, Path]]:
    """As peças de `pasta/pianomidi.csv` (passo 07). O MXL é o `pm-<arquivo>`, com staccato; o
    `<arquivo>.mxl`, com as durações do MIDI, só serve à régua (D22)."""
    return _ler_extras(pasta, "pianomidi", {"mxl": "id", "mid": "arquivo"})


def ler_nifc(pasta: Path) -> dict[str, dict[str, Path]]:
    """As peças de `pasta/nifc.csv` (Instituto Chopin, D21)."""
    return _ler_extras(pasta, "nifc", {"mxl": "id", "mid": "id"})


def _remover_saidas_antigas(out_dir: Path) -> int:
    """Apaga fatias e índice de uma execução anterior (só arquivos gerados aqui)."""
    antigos = [p for kind in KINDS for p in out_dir.glob(f"{kind}-*.zip")]
    indice = out_dir / "entries.csv"
    if indice.exists():
        antigos.append(indice)
    for p in antigos:
        p.unlink()
    return len(antigos)


def _mb(bytes_: int) -> str:
    return f"{bytes_ / (1024 * 1024):,.1f} MiB".replace(",", ".")


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Gera as fatias ZIP do PDMX (passo 03).")
    ap.add_argument(
        "--src",
        required=True,
        type=Path,
        help="pasta com PDMX.csv, mxl.tar.gz e mid.tar.gz",
    )
    ap.add_argument(
        "--out", type=Path, default=Path("dist"), help="pasta de saída (padrão: dist/)"
    )
    ap.add_argument(
        "--shard-mb",
        type=float,
        default=200.0,
        help="tamanho-alvo de cada fatia, em MiB (padrão: 200)",
    )
    ap.add_argument(
        "--lista",
        type=Path,
        help="CSV com a coluna hash: só essas obras (passo 10: dist/piano.csv)",
    )
    ap.add_argument(
        "--mutopia",
        type=Path,
        help="pasta com o mutopia-piano.csv e mutopia/<id>.mxl|mid (passo 19; "
        "geralmente dist/): põe essas peças nas mesmas fatias",
    )
    ap.add_argument(
        "--pianomidi",
        type=Path,
        help="pasta dist/ com as peças do piano-midi.de (passo 09): entram nas "
        "mesmas fatias, com ids pm-*",
    )
    ap.add_argument(
        "--nifc",
        type=Path,
        help="pasta dist/ com as peças do Instituto Chopin (D21), com ids nifc-*",
    )
    args = ap.parse_args(argv)
    if args.shard_mb <= 0:
        ap.error("--shard-mb deve ser positivo")

    src = args.src.expanduser()
    out = args.out.expanduser()
    csv_path = src / "PDMX.csv"
    tars = {kind: src / f"{kind}.tar.gz" for kind in KINDS}
    for caminho in [csv_path, *tars.values()]:
        if not caminho.is_file():
            ap.error(f"arquivo não encontrado: {caminho}")

    out.mkdir(parents=True, exist_ok=True)
    apagados = _remover_saidas_antigas(out)
    if apagados:
        print(f"Removidas {apagados} saídas de uma execução anterior.")

    lista = None
    if args.lista is not None:
        if not args.lista.is_file():
            ap.error(f"arquivo não encontrado: {args.lista}")
        lista = ler_lista(args.lista)
    sel = ler_selecao(csv_path, lista)
    print(
        f"Obras no filtro (no_license_conflict"
        f"{' e na lista ' + args.lista.name if lista is not None else ''}): {sel.obras}"
    )
    for kind in KINDS:
        print(f"  sem arquivo {kind} (NA): {sel.sem_caminho[kind]}")

    extras = {kind: {} for kind in KINDS}
    if args.mutopia is not None:
        extras = ler_mutopia(args.mutopia.expanduser())
        print(f"Mutopia: {len(extras['mxl'])} MXL e {len(extras['mid'])} MIDI")
    for nome, pasta, ler in (
        ("piano-midi.de", args.pianomidi, ler_pianomidi),
        ("Instituto Chopin", args.nifc, ler_nifc),
    ):
        if pasta is None:
            continue
        novos = ler(pasta.expanduser())
        for kind in KINDS:
            repetidos = extras[kind].keys() & novos[kind].keys()
            if repetidos:
                raise ValueError(f"id do {nome} repete outra fonte: {sorted(repetidos)[0]}")
            extras[kind] |= novos[kind]
        print(f"{nome}: {len(novos['mxl'])} MXL e {len(novos['mid'])} MIDI")

    do_acervo = set(sel.caminhos["mxl"].values()) | set(extras["mxl"])
    a_corrigir = {
        h: notas
        for h, cs in correcoes.ler().items()
        if h in do_acervo and (notas := [c for c in cs if c.campo == "nota"])
    }
    print(f"Correções de nota (D28): {len(a_corrigir)} obra(s)")

    limite = int(args.shard_mb * 1024 * 1024)
    linhas: list[tuple] = []
    for kind in KINDS:
        print(f"Gravando {kind} de {tars[kind].name} ...")
        tipo = gravar_tipo(kind, tars[kind], sel.caminhos[kind], out, limite,
                           extras=extras[kind], correcoes_mxl=a_corrigir)
        linhas += tipo.linhas
        print(f"  {kind}: encontrados {tipo.encontrados}, ausentes {len(tipo.ausentes)}")
        for nome in tipo.ausentes[:10]:
            print(f"    ausente: {nome}")
        if len(tipo.ausentes) > 10:
            print(f"    ... e mais {len(tipo.ausentes) - 10}")
        for nome in tipo.fatias:
            print(f"  {nome}: {_mb((out / nome).stat().st_size)}")

    with open(out / "entries.csv", "w", newline="", encoding="utf-8") as f:
        escritor = csv.writer(f)
        escritor.writerow(["hash", "kind", "shard", "data_offset", "size", "crc32"])
        escritor.writerows(linhas)
    print(f"entries.csv: {len(linhas)} entradas")
    return 0


if __name__ == "__main__":
    sys.exit(main())
