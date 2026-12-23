"""Junta os tiles do chao de cima (arte recebida pronta, assets/tiles/topdown/) em folhas,
para o chao ser desenhado com uma textura so (menos desenhos por quadro). So copia os
pixels, sem mudar nenhum; cada tile 32x32, encostados (a Godot poe a folga entre eles
sozinha: use_texture_padding na fonte). Os testes conferem pixel a pixel com os PNG.

- folha_chao.png (cena de teste): linha 0 grama 1-4, 1 terra 1-5, 2 agua 1-3.
- folha_base.png (base/chao.tres): 0 grama 1-4, 1 terra 1-5, 2 agua 1-3, 3 rocha 1-3,
  4 piso (lajes_1, lajes_2_musgo).
- folha_rua.png (rua/chao_rua.tres): 0 terra 1-5, 1 terra roxa 1-4, 2 grama roxa 1-3,
  3 estrada 1-3, 4 estrada roxa 1-3, 5 agua 1-3, 6 agua escura 1-3, 7 agua roxa 1-3.

Cada fonte do TileSet aponta para uma linha da folha (margins), entao o id da fonte
continua dizendo o tipo de chao. Uso: python tools/folha_chao_cima.py
"""
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
PASTA = RAIZ / "assets" / "tiles" / "topdown"
LADO = 32

FOLHAS = {
    "folha_chao.png": [
        ["grama/grama_%d" % i for i in range(1, 5)],
        ["terra/terra_%d" % i for i in range(1, 6)],
        ["agua/agua_%d" % i for i in range(1, 4)],
    ],
    "folha_base.png": [
        ["grama/grama_%d" % i for i in range(1, 5)],
        ["terra/terra_%d" % i for i in range(1, 6)],
        ["agua/agua_%d" % i for i in range(1, 4)],
        ["rocha/rocha_%d" % i for i in range(1, 4)],
        ["piso_pedra/lajes_1", "piso_pedra/lajes_2_musgo"],
    ],
    "folha_rua.png": [
        ["terra/terra_%d" % i for i in range(1, 6)],
        ["rua/terra_roxa_%d" % i for i in range(1, 5)],
        ["rua/grama_roxa_%d" % i for i in range(1, 4)],
        ["rua/estrada_%d" % i for i in range(1, 4)],
        ["rua/estrada_roxa_%d" % i for i in range(1, 4)],
        ["agua/agua_%d" % i for i in range(1, 4)],
        ["rua/agua_escura_%d" % i for i in range(1, 4)],
        ["rua/agua_roxa_%d" % i for i in range(1, 4)],
    ],
}


def main():
    for nome, linhas in FOLHAS.items():
        largura = max(len(l) for l in linhas) * LADO
        folha = Image.new("RGBA", (largura, len(linhas) * LADO), (0, 0, 0, 0))
        for y, linha in enumerate(linhas):
            for x, arquivo in enumerate(linha):
                tile = Image.open(PASTA / (arquivo + ".png")).convert("RGBA")
                assert tile.size == (LADO, LADO), (arquivo, tile.size)
                folha.paste(tile, (x * LADO, y * LADO))
        destino = PASTA / nome
        folha.save(destino)
        print(destino, folha.size)


if __name__ == "__main__":
    main()
