"""Testes do passo 23 (pytest): os métodos do Mutopia (tool/metodos.py), sem rede e sem LilyPond.

Rodar com: pytest tool/test_metodos.py
"""

from argparse import Namespace
from dataclasses import replace

import pytest

import metodos
import mutopia as mu

CLEMENTI = metodos.METODOS["1938"]


def test_csv_do_clementi_tem_as_50_licoes_em_ordem():
    pecas = metodos.pecas(CLEMENTI)
    assert len(pecas) == 77
    assert len({p["peca"] for p in pecas}) == 77
    licoes = [int(p["licao"]) for p in pecas]
    assert licoes == sorted(licoes) and set(licoes) == set(range(1, 51))
    assert all(p["titulo"] and p["compositor"] for p in pecas)
    # o nome do arquivo diz a lição: pega linha trocada no CSV
    assert all(p["peca"].startswith(f"L{int(p['licao']):02d}-") for p in pecas)


def test_aceitas_sao_pecas_do_csv():
    nomes = {p["peca"] for p in metodos.pecas(CLEMENTI)}
    assert set(CLEMENTI.aceitas) <= nomes


def test_expandir_poe_os_includes_locais_uma_vez(tmp_path):
    (tmp_path / "def.ily").write_text('\\version "2.16.1"\nx = 1\n')
    (tmp_path / "mus.ily").write_text('\\version "2.16.1"\n\\include "def.ily"\ny = 2\n')
    (tmp_path / "lyt.ily").write_text(
        '\\version "2.16.1"\n#(ly:set-option \'relative-includes #t)\n\\include "def.ily"\n'
        '\\include "mus.ily"\n\\include "articulate.ly"\n\\score { x }\n')
    texto = metodos.expandir(tmp_path / "lyt.ily", tmp_path, set())
    assert texto.count("x = 1") == 1 and "y = 2" in texto
    assert "\\version" not in texto and "relative-includes" not in texto
    assert '\\include "articulate.ly"' in texto  # o do LilyPond fica


def test_expandir_nao_sai_das_fontes(tmp_path):
    fontes = tmp_path / "f"
    fontes.mkdir()
    (tmp_path / "segredo.ily").write_text("segredo")
    (fontes / "a.ly").write_text('\\include "../segredo.ily"\n')
    assert "\nsegredo" not in "\n" + metodos.expandir(fontes / "a.ly", fontes.resolve(), set())


def _metodo_de_teste(tmp_path, monkeypatch, **mudancas):
    (tmp_path / "pecas.csv").write_text(
        'peca,licao,titulo,compositor\nb,1,"Ária, de teste",A. Autor\na,2,Minueto,B. Autor\n',
        encoding="utf-8")
    monkeypatch.setattr(metodos, "PASTA", tmp_path)
    fontes = tmp_path / "fontes"
    fontes.mkdir()
    for p in ("a", "b"):
        (fontes / f"{p}.ily").write_text(f'\\version "2.16.1"\nvelho = 1\n% {p}\n')
    metodo = metodos.Metodo(
        nome="Método", pecas="pecas.csv", partitura="{peca}.ily",
        cabecalho={"maintainer": 'Fulano "F"'}, remendos=((r"velho = 1", "novo = 1"),))
    return replace(metodo, **mudancas), fontes


def test_montar_na_ordem_do_livro_com_cabecalho_e_remendos(tmp_path, monkeypatch):
    metodo, fontes = _metodo_de_teste(tmp_path, monkeypatch)
    feitas = metodos.montar(metodo, fontes, tmp_path / "out")
    assert [ly.name for ly, _ in feitas] == ["001-b.ly", "002-a.ly"]
    assert [i["posicao"] for _, i in feitas] == ["1", "2"]
    assert feitas[0][1]["titulo"] == "Ária, de teste" and feitas[0][1]["metodo"] == "Método"
    texto = feitas[0][0].read_text(encoding="utf-8")
    assert texto.startswith('\\version "2.16.1"\n\\header {')
    assert 'title = "Ária, de teste"' in texto and 'composer = "A. Autor"' in texto
    assert 'maintainer = "Fulano \\"F\\""' in texto
    assert "novo = 1" in texto and "velho" not in texto


def test_converter_metodo_uma_obra_por_peca(tmp_path, monkeypatch):
    metodo, fontes = _metodo_de_teste(tmp_path, monkeypatch, aceitas={"a": "conferida"})
    args = Namespace(trabalho=tmp_path / "trab")
    (args.trabalho / "fontes").mkdir(parents=True)
    fontes.rename(args.trabalho / "fontes" / "9")

    def converter(args_, ly, saida, metadados=None):
        saida.mkdir(parents=True, exist_ok=True)  # o de verdade apaga e recria
        (saida / "p.musicxml").write_text("<score-partwise/>")
        (saida / "p.mid").write_bytes(b"MThd")
        bate = "b" in ly.stem  # a peça "a" diverge do MIDI, mas é aceita
        x = {"musicxml": "p.musicxml", "midi": "p.mid", "ok": bate, "notas_ok": 9, "notas": 10,
             "avisos": []}
        # a segunda partitura (tabela de ornamentos) não conta
        return {"status": "sem-midi", "partituras": [x, {**x, "midi": None, "ok": None}]}

    monkeypatch.setattr(mu, "converter_fonte", converter)
    dist = tmp_path / "dist"
    dist.mkdir()
    p = {"id": "9", "titulo": "Livro", "compositor": "C", "opus": "Op. 1", "instrumento": "i",
         "licenca": "Public Domain", "arranjador": "", "fonte": ""}
    linhas = mu.converter_metodo(args, p, metodo, dist)
    assert [(l["id"], l["status"], l["titulo"], l["licao"], l["posicao"], l["opus"])
            for l in linhas] == [
        ("mutopia-9-1", "ok", "Ária, de teste", "1", "1", ""),
        ("mutopia-9-2", "ok", "Minueto", "2", "2", "")]
    assert (dist / "mutopia-9-2.mxl").exists() and (dist / "mutopia-9-2.mid").exists()

    # sem estar nas aceitas, a que diverge fica de fora
    linhas = mu.converter_metodo(args, p, replace(metodo, aceitas={}), tmp_path / "dist")
    assert [l["status"] for l in linhas] == ["ok", "midi-difere"]


def test_metodo_entra_na_lista_mesmo_com_outro_instrumento(tmp_path, monkeypatch):
    pecas = [{"id": "1938", "instrumento": "for Piano (método)"},
             {"id": "5", "instrumento": "for Piano Duet"}]
    paginas = iter([pecas])
    monkeypatch.setattr(mu, "abrir", lambda url: b"")
    monkeypatch.setattr(mu, "ler_pagina", lambda texto: next(paginas, []))
    monkeypatch.setattr(mu.time, "sleep", lambda s: None)
    assert mu.etapa_lista(Namespace(trabalho=tmp_path)) == 0
    assert [p["id"] for p in mu.json.loads((tmp_path / "lista.json").read_text())] == ["1938"]
