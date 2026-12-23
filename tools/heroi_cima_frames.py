"""SpriteFrames do heroi da visao de cima (lote T2), so para a cena de teste por enquanto.

Os PNG em assets/tropas_mini/heroi_topdown/ sao ARTE RECEBIDA PRONTA (desenho-do-game,
commit 57b1da7): aqui so se monta o SpriteFrames, nunca se mexe nos PNG.
Quadros 64x64, pe em (32, 55). As tiras andando_* ficam sem uso (a cena corre: correndo_* do commit 4a0db12, 6 quadros).
O "correndo" a 10 quadros/s e o ritmo com o heroi na velocidade cheia; o heroi_cima.gd
passa os quadros pelo chao andado de verdade (5,44 px por quadro). Uso: python tools/heroi_cima_frames.py .
"""
import os, sys

root = sys.argv[1] if len(sys.argv) > 1 else "."
Q = 64
# (animacao, quadros, quadros por segundo [provisorio], repete)
ANIMS = [("parado", 4, 4.0, True), ("correndo", 6, 10.0, True), ("ataque", 3, 12.0, False)]
DIRS = ["baixo", "cima", "direita", "esquerda"]
SAIDA = os.path.join(root, "testes", "cenas", "heroi_cima_frames.tres")

ext, sub, anims = [], [], []
for a, n, fps, loop in ANIMS:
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
open(SAIDA, "w", newline="\n").write(txt)
print(len(anims), "animacoes em", SAIDA)
