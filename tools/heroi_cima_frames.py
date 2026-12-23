"""SpriteFrames do heroi da visao de cima.

Os PNG em assets/tropas_mini/heroi_topdown/ sao ARTE RECEBIDA PRONTA (desenho-do-game:
parado e ataque do 57b1da7, correndo do 4a0db12, morrer do 1a0d144): aqui so se monta o
SpriteFrames, nunca se mexe nos PNG. Quadros 64x64, pe em (32, 55). As tiras andando_*
ficam sem uso (o heroi corre).

Grava dois arquivos:
- testes/cenas/heroi_cima_frames.tres: a cena de teste (parado, correndo, ataque).
- heroi/heroi_cima.tres: o heroi do jogo (o mesmo e mais o morrer), desde o lote 4 da etapa 2.

O "correndo" a 10 quadros/s e o ritmo com o heroi a 1,7 casa por segundo; o heroi passa os
quadros pelo chao andado de verdade (5,44 px por quadro), entao com a Agilidade o ritmo sobe
junto. Uso: python tools/heroi_cima_frames.py .
"""
import os, sys

root = sys.argv[1] if len(sys.argv) > 1 else "."
Q = 64
# (animacao, quadros, quadros por segundo [provisorio], repete)
PARADO = ("parado", 4, 4.0, True)
CORRENDO = ("correndo", 6, 10.0, True)
ATAQUE = ("ataque", 3, 12.0, False)
MORRER = ("morrer", 4, 8.0, False)
DIRS = ["baixo", "cima", "direita", "esquerda"]
SAIDAS = [
    (os.path.join(root, "testes", "cenas", "heroi_cima_frames.tres"), [PARADO, CORRENDO, ATAQUE]),
    (os.path.join(root, "heroi", "heroi_cima.tres"), [PARADO, CORRENDO, ATAQUE, MORRER]),
]

for saida, anims_lista in SAIDAS:
    ext, sub, anims = [], [], []
    for a, n, fps, loop in anims_lista:
        for d in DIRS:
            nm = f"{a}_{d}"
            eid = f"{len(ext) + 1}_{nm}"
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/tropas_mini/heroi_topdown/{nm}.png" id="{eid}"]')
            fr = []
            for i in range(n):
                sid = f"{nm}_{i}"
                sub.append(f'[sub_resource type="AtlasTexture" id="{sid}"]\natlas = ExtResource("{eid}")\nregion = Rect2({i * Q}, 0, {Q}, {Q})\n')
                fr.append(f'{{"duration": 1.0, "texture": SubResource("{sid}")}}')
            anims.append(f'{{"frames": [{", ".join(fr)}], "loop": {"true" if loop else "false"}, "name": &"{nm}", "speed": {fps}}}')
    txt = (f'[gd_resource type="SpriteFrames" load_steps={len(ext) + len(sub) + 1} format=3]\n\n' + "\n".join(ext)
           + "\n\n" + "\n".join(sub) + "\n[resource]\nanimations = [" + ", ".join(anims) + "]\n")
    open(saida, "w", newline="\n").write(txt)
    print(len(anims), "animacoes em", saida)
