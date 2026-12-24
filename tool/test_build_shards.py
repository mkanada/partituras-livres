"""Testes do passo 03 (pytest): tool/build_shards.py com dados sintéticos."""

import csv
import io
import os
import random
import tarfile
import zipfile
import zlib
from pathlib import Path

import pytest

import build_shards as bs


def _escrever_csv(path: Path, linhas: list[dict]) -> None:
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(
            f, fieldnames=["path", "mxl", "mid", "subset:no_license_conflict"]
        )
        w.writeheader()
        w.writerows(linhas)


def _escrever_tar(path: Path, arquivos: dict[str, bytes]) -> None:
    with tarfile.open(path, "w:gz") as tar:
        for nome, dados in arquivos.items():
            info = tarfile.TarInfo(nome)
            info.size = len(dados)
            tar.addfile(info, io.BytesIO(dados))


def _ler_entries(out: Path) -> list[dict]:
    with open(out / "entries.csv", newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def _conteudo_esperado(entrada: dict) -> bytes:
    """Bytes que o teste gravou no tar para esta entrada (ver fixture)."""
    return CONTEUDOS[f"{entrada['kind']}/{entrada['hash']}"]


CONTEUDOS: dict[str, bytes] = {}


@pytest.fixture
def pdmx(tmp_path):
    """PDMX sintético: A e B permitidas, C não permitida, D sem arquivos (NA)."""
    CONTEUDOS.clear()
    src = tmp_path / "src"
    src.mkdir()

    _escrever_csv(
        src / "PDMX.csv",
        [
            {
                "path": "./data/1/11/QmA.json",
                "mxl": "./mxl/1/11/QmA.mxl",
                "mid": "./mid/1/11/QmA.mid",
                "subset:no_license_conflict": "True",
            },
            {
                "path": "./data/1/12/QmB.json",
                "mxl": "./mxl/1/12/QmB.mxl",
                "mid": "./mid/1/12/QmB.mid",
                "subset:no_license_conflict": "True",
            },
            {
                "path": "./data/1/13/QmC.json",
                "mxl": "./mxl/1/13/QmC.mxl",
                "mid": "./mid/1/13/QmC.mid",
                "subset:no_license_conflict": "False",
            },
            {
                "path": "./data/1/14/QmD.json",
                "mxl": "NA",
                "mid": "NA",
                "subset:no_license_conflict": "True",
            },
        ],
    )

    mxl = {
        "mxl/1/11/QmA.mxl": b"A" * 1000,
        "mxl/1/12/QmB.mxl": b"<score-partwise>B</score-partwise>" * 30,
        "mxl/1/13/QmC.mxl": b"C" * 500,  # não permitida
        "mxl/9/99/QmZ.mxl": b"Z" * 500,  # fora do CSV
    }
    # QmB.mid falta no tar: deve ser contado como ausente, sem erro.
    mid = {
        "mid/1/11/QmA.mid": b"MThd" + bytes(range(256)) * 4,
        "mid/1/13/QmC.mid": b"C" * 300,
    }
    for kind, arquivos in (("mxl", mxl), ("mid", mid)):
        for nome, dados in arquivos.items():
            CONTEUDOS[f"{kind}/{Path(nome).stem}"] = dados
    _escrever_tar(src / "mxl.tar.gz", mxl)
    _escrever_tar(src / "mid.tar.gz", mid)
    return src


def _rodar(src: Path, out: Path, shard_mb: float = 200.0) -> None:
    rc = bs.main(["--src", str(src), "--out", str(out), "--shard-mb", str(shard_mb)])
    assert rc == 0


def test_selecao_so_obras_permitidas_e_na_contado_a_parte(pdmx):
    sel = bs.ler_selecao(pdmx / "PDMX.csv")
    assert sel.obras == 3  # A, B e D; C tem no_license_conflict False
    assert sel.caminhos["mxl"] == {
        "mxl/1/11/QmA.mxl": "QmA",
        "mxl/1/12/QmB.mxl": "QmB",
    }
    assert sel.caminhos["mid"] == {
        "mid/1/11/QmA.mid": "QmA",
        "mid/1/12/QmB.mid": "QmB",
    }
    assert sel.sem_caminho == {"mxl": 1, "mid": 1}


def test_hash_repetido_no_csv_e_erro(tmp_path):
    csv_path = tmp_path / "PDMX.csv"
    linha = {
        "path": "./data/1/11/QmA.json",
        "mxl": "./mxl/1/11/QmA.mxl",
        "mid": "./mid/1/11/QmA.mid",
        "subset:no_license_conflict": "True",
    }
    _escrever_csv(csv_path, [linha, dict(linha)])
    with pytest.raises(ValueError, match="repetido"):
        bs.ler_selecao(csv_path)


def test_grava_so_entradas_permitidas(pdmx, tmp_path):
    out = tmp_path / "dist"
    _rodar(pdmx, out)

    entradas = _ler_entries(out)
    pares = sorted((e["kind"], e["hash"]) for e in entradas)
    assert pares == [("mid", "QmA"), ("mxl", "QmA"), ("mxl", "QmB")]

    nomes_nas_fatias = set()
    for fatia in out.glob("*.zip"):
        with zipfile.ZipFile(fatia) as zf:
            nomes_nas_fatias.update(zf.namelist())
    assert nomes_nas_fatias == {"QmA.mxl", "QmB.mxl", "QmA.mid"}


def test_cada_entrada_confere_por_posicao_e_crc(pdmx, tmp_path):
    out = tmp_path / "dist"
    _rodar(pdmx, out)

    entradas = _ler_entries(out)
    assert entradas
    for e in entradas:
        offset, tamanho = int(e["data_offset"]), int(e["size"])
        with open(out / e["shard"], "rb") as f:
            f.seek(offset)
            dados = f.read(tamanho)
        assert len(dados) == tamanho
        assert zlib.crc32(dados) == int(e["crc32"])
        assert dados == _conteudo_esperado(e)


def test_entradas_sao_sem_compressao(pdmx, tmp_path):
    out = tmp_path / "dist"
    _rodar(pdmx, out)
    for fatia in out.glob("*.zip"):
        with zipfile.ZipFile(fatia) as zf:
            assert all(i.compress_type == zipfile.ZIP_STORED for i in zf.infolist())


def test_troca_de_fatia_pelo_limite(tmp_path):
    rng = random.Random(1)
    origem = tmp_path / "mxl.tar.gz"
    arquivos = {
        f"mxl/0/{i:02d}/Qm{i:04d}.mxl": rng.randbytes(rng.randint(100, 900))
        for i in range(30)
    }
    _escrever_tar(origem, arquivos)
    esperados = {nome: Path(nome).stem for nome in arquivos}
    out = tmp_path / "dist"
    out.mkdir()

    limite = 4000
    tipo = bs.gravar_tipo("mxl", origem, esperados, out, limite)

    assert len(tipo.fatias) > 1
    for nome in tipo.fatias:
        assert (out / nome).stat().st_size <= limite
    assert tipo.encontrados == 30
    assert tipo.ausentes == []
    assert len(tipo.linhas) == 30

    for h, kind, shard, offset, size, crc in tipo.linhas:
        with open(out / shard, "rb") as f:
            f.seek(offset)
            dados = f.read(size)
        assert zlib.crc32(dados) == crc
        assert dados == arquivos[f"mxl/0/{int(h[2:]):02d}/{h}.mxl"]


def test_troca_de_fatia_pelo_numero_de_entradas(tmp_path):
    origem = tmp_path / "mid.tar.gz"
    arquivos = {f"mid/0/Qm{i:02d}.mid": bytes([i]) * 10 for i in range(12)}
    _escrever_tar(origem, arquivos)
    esperados = {nome: Path(nome).stem for nome in arquivos}
    out = tmp_path / "dist"
    out.mkdir()

    tipo = bs.gravar_tipo("mid", origem, esperados, out, 10**9, max_entries=5)

    assert tipo.fatias == ["mid-000.zip", "mid-001.zip", "mid-002.zip"]
    contagens = []
    for nome in tipo.fatias:
        with zipfile.ZipFile(out / nome) as zf:
            contagens.append(len(zf.infolist()))
    assert contagens == [5, 5, 2]


def test_saida_deterministica(pdmx, tmp_path):
    a = tmp_path / "a"
    b = tmp_path / "b"
    _rodar(pdmx, a)
    _rodar(pdmx, b)
    nomes = sorted(os.listdir(a))
    assert nomes == sorted(os.listdir(b))
    for nome in nomes:
        assert (a / nome).read_bytes() == (b / nome).read_bytes()


def test_execucao_nova_apaga_saidas_antigas(pdmx, tmp_path):
    out = tmp_path / "dist"
    out.mkdir()
    (out / "mxl-009.zip").write_bytes(b"antigo")
    (out / "entries.csv").write_text("velho")
    _rodar(pdmx, out)
    assert not (out / "mxl-009.zip").exists()
    assert "velho" not in (out / "entries.csv").read_text()


def test_arquivo_de_origem_ausente_da_erro(tmp_path):
    with pytest.raises(SystemExit):
        bs.main(["--src", str(tmp_path), "--out", str(tmp_path / "dist")])


def test_shard_mb_deve_ser_positivo(pdmx, tmp_path):
    with pytest.raises(SystemExit):
        bs.main(["--src", str(pdmx), "--out", str(tmp_path), "--shard-mb", "0"])


def _escrever_lista(path: Path, hashes: list[str]) -> Path:
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["hash", "title"])
        for h in hashes:
            w.writerow([h, "x"])
    return path


def test_lista_restringe_as_obras(pdmx, tmp_path):
    lista = _escrever_lista(tmp_path / "piano.csv", ["QmA"])
    out = tmp_path / "dist"
    rc = bs.main(["--src", str(pdmx), "--out", str(out), "--lista", str(lista)])
    assert rc == 0
    entradas = _ler_entries(out)
    assert {e["hash"] for e in entradas} == {"QmA"}
    assert sorted(e["kind"] for e in entradas) == ["mid", "mxl"]


def test_lista_conta_so_as_obras_dela(pdmx, tmp_path):
    sel = bs.ler_selecao(pdmx / "PDMX.csv", {"QmA", "QmD"})
    assert sel.obras == 2
    assert set(sel.caminhos["mxl"].values()) == {"QmA"}
    assert sel.sem_caminho == {"mxl": 1, "mid": 1}


def test_obra_da_lista_fora_do_filtro_e_erro(pdmx, tmp_path):
    with pytest.raises(ValueError, match="fora do filtro D1"):
        bs.ler_selecao(pdmx / "PDMX.csv", {"QmA", "QmC"})


def test_lista_sem_coluna_hash_e_erro(tmp_path):
    p = tmp_path / "l.csv"
    p.write_text("id\nQmA\n", encoding="utf-8")
    with pytest.raises(ValueError, match="coluna hash"):
        bs.ler_lista(p)


def _pasta_mutopia(tmp_path: Path, ids: list[str]) -> Path:
    pasta = tmp_path / "mut"
    (pasta / "mutopia").mkdir(parents=True)
    _escrever_lista(pasta / "mutopia-piano.csv", ids)
    for i in ids:
        (pasta / "mutopia" / f"{i}.mxl").write_bytes(b"MXL-" + i.encode())
        (pasta / "mutopia" / f"{i}.mid").write_bytes(b"MID-" + i.encode())
    return pasta


def test_mutopia_entra_nas_mesmas_fatias(pdmx, tmp_path):
    out = tmp_path / "dist"
    pasta = _pasta_mutopia(tmp_path, ["mutopia-4", "mutopia-5-2"])
    rc = bs.main(["--src", str(pdmx), "--out", str(out), "--mutopia", str(pasta)])
    assert rc == 0
    entradas = _ler_entries(out)
    assert ("mxl", "mutopia-5-2") in {(e["kind"], e["hash"]) for e in entradas}
    assert ("mid", "mutopia-4") in {(e["kind"], e["hash"]) for e in entradas}
    for e in entradas:
        if not e["hash"].startswith("mutopia-"):
            continue
        with open(out / e["shard"], "rb") as f:
            f.seek(int(e["data_offset"]))
            dados = f.read(int(e["size"]))
        assert zlib.crc32(dados) == int(e["crc32"])
        assert dados == (b"MXL-" if e["kind"] == "mxl" else b"MID-") + e["hash"].encode()


def test_mutopia_sem_arquivo_e_erro(pdmx, tmp_path):
    pasta = _pasta_mutopia(tmp_path, ["mutopia-4"])
    (pasta / "mutopia" / "mutopia-4.mid").unlink()
    with pytest.raises(ValueError, match="falta"):
        bs.main(["--src", str(pdmx), "--out", str(tmp_path / "dist"), "--mutopia", str(pasta)])


# Passo 09: as peças do piano-midi.de (pianomidi.csv e pianomidi/mxl|mid do passo 07).


def _pasta_pianomidi(tmp_path: Path, arquivos: list[str]) -> Path:
    pasta = tmp_path / "pm"
    (pasta / "pianomidi" / "mxl").mkdir(parents=True)
    (pasta / "pianomidi" / "mid").mkdir(parents=True)
    with open(pasta / "pianomidi.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "arquivo", "titulo"])
        for a in arquivos:
            w.writerow([f"pm-{a}", a, "x"])
            # O <arquivo>.mxl é o da régua, sem staccato: não pode ir para o catálogo (D22).
            (pasta / "pianomidi" / "mxl" / f"{a}.mxl").write_bytes(b"da regua")
            (pasta / "pianomidi" / "mxl" / f"pm-{a}.mxl").write_bytes(b"MXL-" + f"pm-{a}".encode())
            (pasta / "pianomidi" / "mid" / f"{a}.mid").write_bytes(b"MID-" + f"pm-{a}".encode())
    return pasta


def test_pianomidi_entra_nas_mesmas_fatias(pdmx, tmp_path):
    out = tmp_path / "dist"
    arquivos = ["alb_esp1", "chpn_p19", "bach_x"]
    pasta = _pasta_pianomidi(tmp_path, arquivos)
    rc = bs.main(["--src", str(pdmx), "--out", str(out), "--pianomidi", str(pasta)])
    assert rc == 0
    entradas = _ler_entries(out)
    pm = {(e["kind"], e["hash"]) for e in entradas if e["hash"].startswith("pm-")}
    assert pm == {(k, f"pm-{a}") for k in ("mxl", "mid") for a in arquivos}
    for e in entradas:
        if not e["hash"].startswith("pm-"):
            continue
        with open(out / e["shard"], "rb") as f:
            f.seek(int(e["data_offset"]))
            dados = f.read(int(e["size"]))
        assert zlib.crc32(dados) == int(e["crc32"])
        assert dados == (b"MXL-" if e["kind"] == "mxl" else b"MID-") + e["hash"].encode()


def test_pianomidi_sem_arquivo_e_erro(pdmx, tmp_path):
    pasta = _pasta_pianomidi(tmp_path, ["alb_esp1"])
    (pasta / "pianomidi" / "mid" / "alb_esp1.mid").unlink()
    with pytest.raises(ValueError, match="falta"):
        bs.main(["--src", str(pdmx), "--out", str(tmp_path / "dist"), "--pianomidi", str(pasta)])


def test_pianomidi_id_repetido_e_erro(pdmx, tmp_path):
    pasta = _pasta_pianomidi(tmp_path, ["alb_esp1"])
    with open(pasta / "pianomidi.csv", "a", encoding="utf-8") as f:
        f.write("pm-alb_esp1,alb_esp1,x\n")
    with pytest.raises(ValueError, match="id repetido"):
        bs.main(["--src", str(pdmx), "--out", str(tmp_path / "dist"), "--pianomidi", str(pasta)])


def test_pianomidi_junto_com_mutopia(pdmx, tmp_path):
    out = tmp_path / "dist"
    mut = _pasta_mutopia(tmp_path, ["mutopia-4"])
    pm = _pasta_pianomidi(tmp_path, ["alb_esp1"])
    rc = bs.main(
        ["--src", str(pdmx), "--out", str(out), "--mutopia", str(mut), "--pianomidi", str(pm)]
    )
    assert rc == 0
    hashes = {e["hash"] for e in _ler_entries(out)}
    assert {"mutopia-4", "pm-alb_esp1"} <= hashes


def test_nifc_entra_nas_mesmas_fatias(pdmx, tmp_path):
    pasta = tmp_path / "fonte"
    for kind in ("mxl", "mid"):
        (pasta / "nifc" / kind).mkdir(parents=True)
        (pasta / "nifc" / kind / f"nifc-ch-1.{kind}").write_bytes(b"dado-" + kind.encode())
    (pasta / "nifc.csv").write_text("id,titulo\nnifc-ch-1,Mazurka\n", encoding="utf-8")
    out = tmp_path / "dist"
    assert bs.main(["--src", str(pdmx), "--out", str(out), "--nifc", str(pasta)]) == 0
    with open(out / "entries.csv", newline="", encoding="utf-8") as f:
        kinds = [l["kind"] for l in csv.DictReader(f) if l["hash"] == "nifc-ch-1"]
    assert sorted(kinds) == ["mid", "mxl"]
