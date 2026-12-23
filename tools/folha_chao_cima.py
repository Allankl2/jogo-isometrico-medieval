"""Junta os tiles do chao de cima (arte recebida pronta, assets/tiles/topdown/) numa folha
so, para a cena de teste desenhar o chao com uma textura (menos desenhos por quadro).
So copia os pixels, sem mudar nenhum: linha 0 grama 1-4, linha 1 terra 1-5, linha 2 agua 1-3,
cada tile 32x32, encostados (a Godot poe a folga entre eles sozinha: TileSet com
use_texture_padding na fonte). O teste testes_visao_cima.gd confere pixel a pixel com os PNG.

Uso: python tools/folha_chao_cima.py
"""
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
PASTA = RAIZ / "assets" / "tiles" / "topdown"
LINHAS = [("grama", 4), ("terra", 5), ("agua", 3)]
LADO = 32


def main():
    largura = max(n for _, n in LINHAS) * LADO
    folha = Image.new("RGBA", (largura, len(LINHAS) * LADO), (0, 0, 0, 0))
    for y, (tipo, n) in enumerate(LINHAS):
        for x in range(n):
            tile = Image.open(PASTA / tipo / f"{tipo}_{x + 1}.png").convert("RGBA")
            assert tile.size == (LADO, LADO), tile.size
            folha.paste(tile, (x * LADO, y * LADO))
    destino = PASTA / "folha_chao.png"
    folha.save(destino)
    print(destino, folha.size)


if __name__ == "__main__":
    main()
