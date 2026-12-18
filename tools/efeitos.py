"""Rastros da espada do heroi (golpe horizontal e vertical), em pixel art.
Cada arquivo e uma tira de 3 quadros de 48x48: o arco aparecendo, completo e sumindo.
Pe do heroi no quadro: x 24, y 40 (o sprite do heroi, 24x24 com pe em 11,21, fica em 13,19).
Gera assets/efeitos/rastro_<tipo>_<direcao>.png e assets/efeitos/folha.png (so para conferir)."""
import os, math
from PIL import Image
Q = 48; PE = (24, 40)
NUCLEO = (255, 255, 255, 255); BORDA = (127, 231, 242, 255); CAUDA = (79, 184, 214, 200)

def arco(cx, cy, rx, ry, a0, a1, prog, alfa=1.0):
    im = Image.new('RGBA', (Q, Q)); px = im.load()
    n = 90; fim = a0 + (a1 - a0) * prog
    for i in range(n + 1):
        a = a0 + (fim - a0) * i / n
        t = i / n  # 0 = cauda, 1 = ponta
        for dr, cor in ((0, NUCLEO), (1, BORDA), (-1, BORDA), (2, CAUDA)):
            if dr == 2 and t < 0.6: continue
            if cor is NUCLEO and t < 0.25: cor = BORDA
            if t < 0.15 and dr != 0: continue
            x = round(cx + (rx + dr) * math.cos(a)); y = round(cy + (ry + dr * ry / rx) * math.sin(a))
            if 0 <= x < Q and 0 <= y < Q:
                r, g, b, al = cor
                if px[x, y][3] < al: px[x, y] = (r, g, b, int(al * alfa))
    return im

def tira(quadros):
    out = Image.new('RGBA', (Q * len(quadros), Q))
    for i, q in enumerate(quadros): out.alpha_composite(q, (i * Q, 0))
    return out

def rastros(tipo, frente):
    # direcao "sudeste" (direita); sudoeste e noroeste sao o espelho
    cx, cy = PE[0] + 3, PE[1] - 9
    if tipo == 'horizontal':
        rx, ry = 17, 7
        a0, a1 = (math.radians(200), math.radians(-20)) if frente else (math.radians(160), math.radians(380))
        cy += 2 if frente else -3
    else:
        rx, ry = 9, 15
        cx += 5; a0, a1 = math.radians(-100), math.radians(80)
        if not frente: cx -= 2; cy -= 2
    return [arco(cx, cy, rx, ry, a0, a1, 0.55), arco(cx, cy, rx, ry, a0, a1, 1.0), arco(cx, cy, rx, ry, a0 + (a1 - a0) * 0.45, a1, 1.0, 0.55)]

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'efeitos'); os.makedirs(OUT, exist_ok=True)
DIRS = {'sudeste': (True, False), 'sudoeste': (True, True), 'nordeste': (False, False), 'noroeste': (False, True)}
linhas = []
for tipo in ('horizontal', 'vertical'):
    for d, (frente, espelho) in DIRS.items():
        q = rastros(tipo, frente)
        if espelho: q = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in q]
        t = tira(q); t.save(f'{OUT}/rastro_{tipo}_{d}.png'); linhas.append(t)
folha = Image.new('RGBA', (Q * 3, Q * len(linhas)))
for i, l in enumerate(linhas): folha.alpha_composite(l, (0, i * Q))
folha.save(f'{OUT}/folha.png'); print('ok')
