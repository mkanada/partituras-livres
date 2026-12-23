"""Testes do lote do piano-midi.de (plano 22, passo 07). Só biblioteca padrão: roda sem mido."""
import csv
import io
import os
import tempfile
import unittest
import zipfile
from pathlib import Path

import pianomidi as pm

SRC_REAL = Path(os.path.expanduser("~/dados/piano-midi.de/midis"))


def veredito(**mudancas):
    """Veredito de peça convertida e aprovada, como o de regua/medir.avaliar_peca."""
    r = dict(convertida=True, compassos_fechados=True, clave_ok=True, armadura_igual_meta=True,
             vozes_max_2=True, fidelidade=0.97, fusas=10, tercinas=0, notas_ref=100, erro=None)
    r.update(mudancas)
    return r


class NomesTest(unittest.TestCase):
    def test_titulo_com_compositor_e_humanizado(self):
        self.assertEqual(pm.titulo_de("chpn-p19", "Chopin"), "Chopin — Chpn P19")

    def test_titulo_separa_underscores(self):
        self.assertEqual(pm.titulo_de("mz_545_1", "Mozart"), "Mozart — Mz 545 1")

    def test_id_tem_prefixo_pm(self):
        self.assertEqual(pm.id_de("chpn-p19"), "pm-chpn-p19")

    def test_compositor_pelo_prefixo(self):
        tabela = pm.tabela_compositores()
        self.assertEqual(pm.compositor_de("chpn-p19", tabela), "Chopin")
        self.assertEqual(pm.compositor_de("scn68_12", tabela), "Schumann")
        self.assertEqual(pm.compositor_de("bach_846", tabela), "Bach")

    def test_prefixo_sem_compositor_erra(self):
        with self.assertRaises(KeyError):
            pm.compositor_de("xyz_1", pm.tabela_compositores())


class ListaTest(unittest.TestCase):
    def test_ignora_format_e_bk_xmas(self):
        with tempfile.TemporaryDirectory() as d:
            for nome in ["chpn-p1.mid", "chpn-p1_format0.mid", "bk_xmas1.mid",
                         "bor_ps1_format4.mid", "bor_ps1_format5.mid", "scn68_12_format.mid",
                         "bor_ps1.mid", "leia.txt"]:
                Path(d, nome).write_bytes(b"")
            self.assertEqual(pm.nomes_das_pecas(Path(d)), ["bor_ps1", "chpn-p1"])

    def test_lista_grava_csv_com_colunas(self):
        with tempfile.TemporaryDirectory() as d:
            src, out = Path(d, "midis"), Path(d, "saida")
            src.mkdir()
            Path(src, "chpn-p19.mid").write_bytes(b"")
            Path(src, "mz_545_1.mid").write_bytes(b"")
            self.assertEqual(pm.lista(src, out), 2)
            with open(out / "lista.csv", newline="", encoding="utf-8") as f:
                linhas = list(csv.DictReader(f))
            self.assertEqual([l["arquivo"] for l in linhas], ["chpn-p19", "mz_545_1"])
            self.assertEqual(linhas[0]["compositor"], "Chopin")
            self.assertEqual(linhas[0]["titulo"], "Chopin — Chpn P19")

    def test_todas_as_pecas_reais_tem_compositor(self):
        if not SRC_REAL.is_dir():
            self.skipTest("sem a pasta de MIDIs do piano-midi.de")
        tabela = pm.tabela_compositores()
        for arquivo in pm.nomes_das_pecas(SRC_REAL):
            pm.compositor_de(arquivo, tabela)


class AdmissaoTest(unittest.TestCase):
    def test_peca_aprovada_entra(self):
        self.assertEqual(pm.motivo_de_fora(veredito(), 50), "")

    def test_reprova_por_campo_da_regua_com_motivo(self):
        motivo = pm.motivo_de_fora(veredito(clave_ok=False), 50)
        self.assertIn("clave_ok", motivo)

    def test_reprova_fidelidade_abaixo_de_095(self):
        self.assertIn("fidelidade", pm.motivo_de_fora(veredito(fidelidade=0.94), 50))
        self.assertEqual(pm.motivo_de_fora(veredito(fidelidade=0.95), 50), "")

    def test_mais_de_mil_fusas_fica_de_fora(self):
        self.assertEqual(pm.motivo_de_fora(veredito(fusas=1000), 50), "")
        self.assertIn("1000 fusas", pm.motivo_de_fora(veredito(fusas=1001), 50))

    def test_so_peca_sem_compasso_fica_de_fora(self):
        # decisão do arquiteto após a parada no 07: sem limite de 4 a 200 compassos nesta fonte
        self.assertEqual(pm.motivo_de_fora(veredito(), 1), "")
        self.assertEqual(pm.motivo_de_fora(veredito(), 500), "")
        self.assertIn("compassos", pm.motivo_de_fora(veredito(), 0))

    def test_peca_nao_convertida_fica_de_fora(self):
        motivo = pm.motivo_de_fora(dict(convertida=False, erro="ValueError: x"), None)
        self.assertIn("não convertida", motivo)


def test_ataques_ignora_ligadura_e_duracao():
    def nota(passo, dur, extra="", antes=""):
        return (f"<note>{antes}<pitch><step>{passo}</step><octave>4</octave></pitch>"
                f"<duration>{dur}</duration>{extra}</note>")
    cab = "<score-partwise><part><measure><attributes><divisions>4</divisions></attributes>"
    fim = "</measure></part></score-partwise>"
    a = cab + nota("C", 4) + nota("E", 4, antes="<chord/>") + nota("D", 4) + fim
    b = (cab + nota("C", 2, '<tie type="start"/>') + nota("E", 2, antes="<chord/>")
         + nota("C", 2, '<tie type="stop"/>') + nota("D", 1) + fim)
    assert pm.ataques(a.encode()) == pm.ataques(b.encode()) == [
        (0, 0, 60), (0, 0, 64), (0, 1, 62)]


def mxl_com(xml: bytes) -> bytes:
    """Um MXL mínimo: container.xml apontando para partitura.xml."""
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr("META-INF/container.xml",
                    '<container><rootfiles><rootfile full-path="partitura.xml"/></rootfiles></container>')
        zf.writestr("partitura.xml", xml)
    return buf.getvalue()


class XmlTest(unittest.TestCase):
    def test_descompacta_so_as_aceitas(self):
        with tempfile.TemporaryDirectory() as d:
            out = Path(d, "pianomidi")
            Path(d, "pianomidi.csv").write_text("id,arquivo\npm-a,a\n", encoding="utf-8")
            (out / "mxl").mkdir(parents=True)
            (out / "mxl" / "pm-a.mxl").write_bytes(mxl_com(b"<score-partwise/>"))
            (out / "mxl" / "pm-b.mxl").write_bytes(mxl_com(b"<outra/>"))  # reprovada: não sai
            gravados, erros = pm.xml(out)
            self.assertEqual((gravados, erros), (1, []))
            self.assertEqual(Path(out, "musicxml", "pm-a.musicxml").read_bytes(), b"<score-partwise/>")
            self.assertFalse(Path(out, "musicxml", "pm-b.musicxml").exists())

    def test_mxl_faltando_ou_quebrado_vira_erro_sem_parar(self):
        with tempfile.TemporaryDirectory() as d:
            out = Path(d, "pianomidi")
            Path(d, "pianomidi.csv").write_text("id,arquivo\npm-a,a\npm-c,c\npm-d,d\n", encoding="utf-8")
            (out / "mxl").mkdir(parents=True)
            (out / "mxl" / "pm-a.mxl").write_bytes(mxl_com(b"<score-partwise/>"))
            (out / "mxl" / "pm-d.mxl").write_bytes(b"nao e zip")
            gravados, erros = pm.xml(out)
            self.assertEqual(gravados, 1)
            self.assertEqual(len(erros), 2)
            self.assertTrue(erros[0].startswith("pm-c:"))
            self.assertTrue(erros[1].startswith("pm-d:"))


if __name__ == "__main__":
    unittest.main()
