"""Gera os ícones do app (partitura aberta) a partir de app/assets/icon/icon.svg.

Uso (na raiz do repositório):  python3 tool/gerar_icone.py

Precisa do Pillow e do Chromium ou Chrome (variável CHROME para outro caminho).
Escreve app/assets/icon/icon.png (1024 px) e, em app/android/app/src/main/res:
- mipmap-*/ic_launcher.png: ícone inteiro, para o Android 7;
- mipmap-*/ic_launcher_foreground.png e ic_launcher_monochrome.png: camadas do
  ícone adaptável (Android 8 em diante) e do ícone com a cor do tema (Android 13);
- mipmap-anydpi-v26/ic_launcher.xml e values/ic_launcher_background.xml.

Trocar a arte: editar o icon.svg. O primeiro <rect> é o fundo, e o desenho tem de
caber no círculo de raio 469 em volta do centro (a zona segura do Android). A clave
é um contorno da fonte Bravura (SIL OFL).
"""
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[1]
ARTE = RAIZ / "app/assets/icon/icon.svg"
RES = RAIZ / "app/android/app/src/main/res"
DENSIDADES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
PAGINAS = ("#FAF8F2", "#E9E4D6")  # no ícone monocromático, só as páginas são cheias
# A camada adaptável tem 108 dp e o Android mostra os 72 do meio: a arte ganha margem.
JANELA_ADAPTAVEL = "-256 -256 1536 1536"

XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Gerado por tool/gerar_icone.py. -->
"""


def _svg(conteudo: str, janela: str) -> str:
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{janela}" '
            f'width="1024" height="1024">{conteudo}</svg>')


def _monocromatico(desenho: str) -> str:
    """As páginas em branco, com a clave e as notas vazadas (sem as pautas, que ali confundem)."""
    desenho = re.sub(r"<path[^>]*stroke=[^>]*/>", "", desenho)

    def cor(m: re.Match) -> str:
        if m[1].upper() in PAGINAS:
            return "#FFF"
        return "#000"

    mascara = re.sub(r"(#[0-9A-Fa-f]{6})", cor, desenho)
    return (f'<mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">'
            f'{mascara}</mask><rect width="1024" height="1024" fill="#FFF" mask="url(#m)"/>')


def _renderizar(svg: str, pasta: Path) -> Image.Image:
    chrome = os.environ.get("CHROME") or next(
        filter(None, map(shutil.which, ("chromium", "google-chrome"))), None)
    if not chrome:
        raise SystemExit("Falta o Chromium ou o Chrome para desenhar o SVG.")
    html, png = pasta / "i.html", pasta / "i.png"
    html.write_text(f"<style>body{{margin:0}}svg{{display:block}}</style>{svg}", "utf-8")
    png.unlink(missing_ok=True)
    subprocess.run([chrome, "--headless", "--no-sandbox", "--disable-gpu",
                    "--default-background-color=00000000", "--window-size=1024,1024",
                    f"--screenshot={png}", html.as_uri()],
                   check=True, capture_output=True, timeout=90)
    with Image.open(png) as img:
        return img.convert("RGBA")


def _gravar(img: Image.Image, nome: str, dp: int) -> None:
    for densidade, escala in DENSIDADES.items():
        pasta = RES / f"mipmap-{densidade}"
        pasta.mkdir(parents=True, exist_ok=True)
        px = round(dp * escala)
        img.resize((px, px), Image.LANCZOS).save(pasta / f"{nome}.png", optimize=True)


def main() -> None:
    conteudo = re.search(r"<svg[^>]*>(.*)</svg>", ARTE.read_text("utf-8"), re.S)[1]
    fundo = re.search(r'<rect[^>]*fill="(#[0-9A-Fa-f]{6})"[^>]*/>', conteudo)
    desenho = conteudo.replace(fundo[0], "", 1)
    saida = RAIZ / "dist"  # o Chromium do snap não grava em /tmp nem em pastas ocultas
    saida.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=saida, prefix="icone-") as tmp:
        pasta = Path(tmp)
        inteiro = _renderizar(_svg(conteudo, "0 0 1024 1024"), pasta).convert("RGB")
        frente = _renderizar(_svg(desenho, JANELA_ADAPTAVEL), pasta)
        mono = _renderizar(_svg(_monocromatico(desenho), JANELA_ADAPTAVEL), pasta)
    inteiro.save(RAIZ / "app/assets/icon/icon.png", optimize=True)
    _gravar(inteiro, "ic_launcher", 48)
    _gravar(frente, "ic_launcher_foreground", 108)
    _gravar(mono, "ic_launcher_monochrome", 108)
    (RES / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    (RES / "mipmap-anydpi-v26/ic_launcher.xml").write_text(XML + """\
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
""", "utf-8")
    (RES / "values/ic_launcher_background.xml").write_text(XML + f"""\
<resources>
    <color name="ic_launcher_background">{fundo[1]}</color>
</resources>
""", "utf-8")
    print(f"ícones gravados em {RES}")


if __name__ == "__main__":
    main()
