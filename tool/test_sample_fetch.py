"""Testes de tool/sample_fetch.py (passo 05). Rodar com: pytest tool/"""

import io
import sqlite3
import sys
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

import sample_fetch as sf  # noqa: E402


def _mxl_bytes() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as z:
        z.writestr("META-INF/container.xml", "<container/>")
        z.writestr("obra.xml", "<score-partwise/>")
    return buf.getvalue()


def _amostra(kind: str, corpo: bytes, off: int = 10) -> sf.Amostra:
    return sf.Amostra("Qmtest", kind, 0, off, len(corpo), zlib.crc32(corpo))


def test_mxl_bom_passa():
    corpo = _mxl_bytes()
    am = _amostra("mxl", corpo)
    assert sf.conferir(am, 206, f"bytes 10-{10 + len(corpo) - 1}/999", corpo) == []


def test_status_200_e_rejeitado():
    corpo = _mxl_bytes()
    am = _amostra("mxl", corpo)
    erros = sf.conferir(am, 200, None, corpo)
    assert any("status 200" in e for e in erros)


def test_content_range_errado_e_rejeitado():
    corpo = _mxl_bytes()
    am = _amostra("mxl", corpo)
    erros = sf.conferir(am, 206, "bytes 0-5/999", corpo)
    assert any("Content-Range" in e for e in erros)


def test_crc_errado_e_rejeitado():
    corpo = _mxl_bytes()
    am = sf.Amostra("Qmtest", "mxl", 0, 10, len(corpo), 1234)
    erros = sf.conferir(am, 206, f"bytes 10-{10 + len(corpo) - 1}/999", corpo)
    assert any("CRC32" in e for e in erros)


def test_tamanho_errado_para_antes_do_crc():
    corpo = _mxl_bytes()
    am = sf.Amostra("Qmtest", "mxl", 0, 10, len(corpo) + 1, zlib.crc32(corpo))
    erros = sf.conferir(am, 206, f"bytes 10-{10 + len(corpo)}/999", corpo)
    assert erros == [f"tamanho {len(corpo)}, esperado {len(corpo) + 1}"]


def test_mxl_sem_container_e_rejeitado():
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("outro.xml", "<x/>")
    corpo = buf.getvalue()
    assert sf.conferir_mxl(corpo) == ["MXL sem META-INF/container.xml"]


def test_mxl_que_nao_e_zip_e_rejeitado():
    assert sf.conferir_mxl(b"PK\x03\x04lixo") != []
    assert sf.conferir_mxl(b"nada") == ["MXL não começa com PK\\x03\\x04"]


def test_midi():
    assert sf.conferir_midi(b"MThd\x00\x00\x00\x06") == []
    assert sf.conferir_midi(b"RIFF") == ["MIDI não começa com MThd"]


def test_url_da_fatia_tem_tres_digitos():
    assert sf.url_da_fatia("http://h:8080/", "mid", 5) == "http://h:8080/mid-005.zip"


def test_sortear_com_banco_sintetico(tmp_path):
    db = tmp_path / "i.sqlite"
    con = sqlite3.connect(db)
    con.execute(
        "CREATE TABLE works (id INTEGER PRIMARY KEY, hash TEXT, "
        "mxl_shard INT, mxl_off INT, mxl_len INT, mxl_crc INT, "
        "mid_shard INT, mid_off INT, mid_len INT, mid_crc INT)"
    )
    con.executemany(
        "INSERT INTO works VALUES (?,?,?,?,?,?,?,?,?,?)",
        [
            (1, "a", 0, 10, 20, 1, 1, 30, 40, 2),
            (2, "b", 0, 60, 5, 3, None, None, None, None),
            (3, "c", None, None, None, None, None, None, None, None),  # sem nada
        ],
    )
    con.commit()
    con.close()
    obras = sf.sortear(db, 10, seed=1)
    assert sorted(h for h, _ in obras) == ["a", "b"]  # "c" fica de fora
    por_hash = dict(obras)
    assert [a.kind for a in por_hash["a"]] == ["mxl", "mid"]
    assert [a.kind for a in por_hash["b"]] == ["mxl"]
