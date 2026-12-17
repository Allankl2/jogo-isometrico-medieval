"""Gera os PNGs da interface: assets/ui/selecao.png (losango 32x16) e
assets/ui/icones/{ouro,madeira,pedra,comida}.png (16x16). Rode: python tools/ui_icones.py"""
import os
from PIL import Image
RAIZ = os.path.join(os.path.dirname(__file__), '..', 'assets', 'ui')
os.makedirs(os.path.join(RAIZ, 'icones'), exist_ok=True)

def hexc(h, a=255):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)

# --- losango de selecao 32x16: contorno amarelo de 2 px + preenchimento leve
sel = Image.new('RGBA', (32, 16), (0, 0, 0, 0))
for y in range(16):
    r = y if y < 8 else 15 - y
    x0, x1 = 15 - 2 * r, 16 + 2 * r
    for x in range(x0, x1 + 1):
        borda = x <= x0 + 1 or x >= x1 - 1 or r == 0
        sel.putpixel((x, y), hexc('#FFD84A') if borda else hexc('#FFE98A', 70))
sel.save(os.path.join(RAIZ, 'selecao.png'))

# --- icones 16x16 desenhados por mapa de caracteres
PAL = {'k': '#2A1D1A', 'y': '#FFD84A', 'Y': '#FFF2A8', 'o': '#D99A1E', 'b': '#8A5A2B', 'B': '#B57A3E',
       'l': '#D9A866', 'g': '#8F8676', 'G': '#C2B8A6', 'W': '#E6DFD2', 'r': '#C8402E', 'R': '#E86A4F',
       'w': '#F6E9D8', 'n': '#3E7D32'}
ICONES = {
'ouro': [
"................",
".....kkkkkk.....",
"...kkyyyyyykk...",
"..kyyYYyyyyyok..",
"..kyYyyyyyyyok..",
".kyyYyykkyyyyok.",
".kyyyykyykyyyok.",
".kyyyyykyyyyyok.",
".kyyyyyykyyyyok.",
".kyyyykyykyyyok.",
".kyyyyykkyyyyok.",
"..kyyyyyyyyyok..",
"..kooyyyyyyook..",
"...kkooooookk...",
".....kkkkkk.....",
"................"],
'madeira': [
"................",
"................",
"..........kkkk..",
"........kkBBBBk.",
"......kkBBbbblBk",
"....kkBBbbbbklBk",
"..kkBBbbbbbbklBk",
".kBBbbbbbbbbkBk.",
".kbbbbbbbbbbkk..",
"kllkbbbbbbbk....",
"klBlkbbbbkk.....",
"kllBlkbkk.......",
".kllBlk.........",
"..kkkk..........",
"................",
"................"],
'pedra': [
"................",
"................",
"......kkkk......",
"....kkGWGGkk....",
"...kGWWGGGGgk...",
"..kGWGGGGGGggk..",
"..kGGGGGkGGggk..",
".kGGGGGGGkgggk..",
".kGGGGGGGGggggk.",
".kgGGGGGGggggkk.",
".kggGGGGggggggk.",
"..kgggggggggkk..",
"...kkkkkkkkk....",
"................",
"................",
"................"],
'comida': [
"................",
"........kk......",
".......knnk.....",
"....kkkkkn......",
"...kRRRRkRkk....",
"..kRRwRRRRRRk...",
"..kRwRRRRRRRk...",
".kRRRRRRRRRRrk..",
".kRRRRRRRRRRrk..",
".kRRRRRRRRRrrk..",
".kRRRRRRRRrrrk..",
"..krRRRRRrrrk...",
"..krrrrrrrrrk...",
"...kkrrrrrkk....",
".....kkkkk......",
"................"],
}
for nome, linhas in ICONES.items():
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
    for y, linha in enumerate(linhas):
        for x, ch in enumerate(linha):
            if ch != '.': im.putpixel((x, y), hexc(PAL[ch]))
    im.save(os.path.join(RAIZ, 'icones', nome + '.png'))
print('ok')
