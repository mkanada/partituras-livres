"""Gera o ícone do app (placeholder: teclado de piano) em todas as densidades.

Uso (na raiz do repositório):  python3 tool/gerar_icone.py

Escreve app/assets/icon/icon.png (1024 px, fonte) e os ic_launcher.png de
app/android/app/src/main/res/mipmap-*. Trocar a arte: editar o desenho aqui
ou substituir o icon.png e redimensionar os mipmaps.
"""
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[1]
AZUL = (29, 53, 87)
BRANCO = (250, 248, 242)
PRETO = (18, 30, 48)
DENSIDADES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}


def desenhar(tamanho: int = 1024) -> Image.Image:
    s = tamanho
    img = Image.new("RGB", (s, s), AZUL)
    d = ImageDraw.Draw(img)
    margem = s * 0.146
    topo = s * 0.293
    base = s - margem
    w = (s - 2 * margem) / 7
    for i in range(7):
        x0 = margem + i * w
        d.rectangle([x0 + 6, topo, x0 + w - 6, base], fill=BRANCO)
    bw = w * 0.6
    bh = (base - topo) * 0.6
    for i in [0, 1, 3, 4, 5]:
        cx = margem + (i + 1) * w
        d.rectangle([cx - bw / 2, topo, cx + bw / 2, topo + bh], fill=PRETO)
    return img


def main() -> None:
    fonte = desenhar(1024)
    (RAIZ / "app/assets/icon").mkdir(parents=True, exist_ok=True)
    fonte.save(RAIZ / "app/assets/icon/icon.png")
    for nome, px in DENSIDADES.items():
        pasta = RAIZ / f"app/android/app/src/main/res/mipmap-{nome}"
        pasta.mkdir(parents=True, exist_ok=True)
        fonte.resize((px, px), Image.LANCZOS).save(pasta / "ic_launcher.png")
        print(pasta / "ic_launcher.png", px)


if __name__ == "__main__":
    main()
