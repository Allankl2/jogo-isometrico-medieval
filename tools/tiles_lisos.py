"""Tiles de cor lisa, PROVISORIOS, so para a cena de teste da visao de cima (lote T1).

O jogo de verdade nao usa estes tiles (um teste confere). Liberados pelo Allan em 23/12
so para a cena de teste; a arte de verdade vem depois.
Uso: python tools/tiles_lisos.py   (grava em assets/tiles/lisos/)
"""
import os
from PIL import Image

LADO = 32  # casa quadrada de 32x32 pixels
CORES = {  # cor de dentro, cor da borda de 1 pixel (deixa a grade visivel)
    "grama": ((86, 160, 72), (70, 136, 60)),
    "terra": ((150, 108, 68), (128, 90, 56)),
    "agua": ((58, 112, 196), (46, 92, 170)),
}


def main() -> None:
    pasta = os.path.join(os.path.dirname(__file__), "..", "assets", "tiles", "lisos")
    os.makedirs(pasta, exist_ok=True)
    for nome, (dentro, borda) in CORES.items():
        img = Image.new("RGBA", (LADO, LADO), (*borda, 255))
        img.paste((*dentro, 255), (1, 1, LADO - 1, LADO - 1))
        img.save(os.path.join(pasta, nome + ".png"))
        print("gravado", nome)


if __name__ == "__main__":
    main()
