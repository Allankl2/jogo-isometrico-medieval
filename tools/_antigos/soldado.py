"""Soldado desenhado pixel a pixel, sem IA.

Uso: python tools/soldado.py <pasta do projeto>

Gera em assets/tropas/soldado/ uma tira horizontal (quadros de 32x32) por
animacao e direcao: parado_, andar_, atacar_, morrer_ + sudeste/sudoeste/
nordeste/noroeste. Tambem gera previas em assets/_preview/.

Desenho base: 'se' (frente, 3/4 olhando para baixo-direita) e 'ne' (costas,
olhando para cima-direita). 'so' e 'no' sao os espelhos.
"""
import math
import os
import sys
from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
W = H = 32


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


# Paleta: contorno e madeira vem da terra/pedra aprovadas; azul = tropas do jogador
C = {
    "out": hx("1e0e16"),
    "steel_hi": hx("e4e8f2"), "steel": hx("b5b8cb"), "steel_mid": hx("8a8ea3"), "steel_dk": hx("606374"),
    "skin_hi": hx("ffd9ad"), "skin": hx("f2b98a"), "skin_dk": hx("c98a62"),
    "eye": hx("1e0e16"), "eye_hi": hx("ffffff"), "blush": hx("f08a7a"),
    "hair": hx("8f6442"), "hair_dk": hx("5d3a27"),
    "blue_hi": hx("5aa0ff"), "blue": hx("2f6fe0"), "blue_dk": hx("1f4aa8"), "blue_dd": hx("16337a"),
    "wood_hi": hx("c08a4f"), "wood": hx("8f6442"), "wood_dk": hx("5d3a27"),
    "belt": hx("5d2627"), "gold": hx("f6c945"), "gold_dk": hx("b8862a"),
    "pants": hx("3d3552"), "boot": hx("5d2627"), "boot_hi": hx("8f6442"),
    "blade_hi": hx("f4f7ff"), "blade": hx("c4cadb"), "blade_dk": hx("7d8296"),
    "swoosh": hx("ffffff", 200), "swoosh2": hx("cfe4ff", 140),
}
SHADOW = (0, 0, 0, 70)


class Canvas:
    def __init__(self):
        self.px = {}
        self.fx = {}  # efeitos sem contorno (rastro do golpe)

    def put(self, x, y, c):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < W and 0 <= y < H:
            self.px[(x, y)] = C[c]

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)

    def ellipse(self, cx, cy, rx, ry, shade):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    c = shade(dx, dy)
                    if c:
                        self.put(x, y, c)

    def line(self, x0, y0, x1, y1, c, steps=None):
        n = steps or int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
        for i in range(n + 1):
            t = i / n
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)

    def image(self):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        filled = set(self.px)
        for (x, y) in filled:
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in filled and 0 <= nx < W and 0 <= ny < H:
                    im.putpixel((nx, ny), C["out"])
        for (x, y), c in self.px.items():
            im.putpixel((x, y), c)
        for (x, y), c in self.fx.items():
            if (x, y) not in filled:
                im.putpixel((x, y), c)
        return im


def lit(dx, dy, hi, mid, dk, dd=None):
    v = dx * 0.7 + dy * 0.7
    if v < -0.45:
        return hi
    if v < 0.35:
        return mid
    if dd and v > 0.85:
        return dd
    return dk


# ---------------------------------------------------------------- partes

def legs(cv, lift_l=0, lift_r=0, sq=0):
    """lift = quanto a perna sobe (passo). sq = agachar (pernas encolhem)."""
    for lx, lift in ((12, lift_l), (17, lift_r)):
        top = 24 + sq
        bot = 28 - lift
        if bot - 1 > top:
            cv.rect(lx, top, lx + 2, bot - 2, "pants")
        cv.rect(lx, bot - 1, lx + 2, bot, "boot")
        cv.put(lx, bot - 1, "boot_hi")


def tunic(cv, b, front=True):
    for y in range(17 + b, 26):
        half = 5 if y < 22 + b else 6
        x0, x1 = 16 - half, 15 + half
        for x in range(x0, x1 + 1):
            t = (x - x0) / max(1, x1 - x0)
            c = "blue_hi" if t < 0.2 else ("blue" if t < 0.7 else "blue_dk")
            cv.put(x, y, c)
    cv.rect(10, 25, 21, 25, "blue_dk")
    cv.rect(18, 25, 21, 25, "blue_dd")
    cv.rect(11, 21 + b, 20, 21 + b, "belt")
    if front:
        cv.rect(15, 21 + b, 16, 21 + b, "gold")
    else:
        cv.rect(15, 18 + b, 16, 20 + b, "blue_dk")  # costura nas costas


def arm(cv, sx, sy, hx_, hy):
    """Manga azul do ombro (sx,sy) ate a mao (hx_,hy), mao 3x3 de pele."""
    for ox in (-1, 0, 1):
        cv.line(sx + ox, sy, hx_ + ox, hy - 1, "blue")
    cv.line(sx - 1, sy, hx_ - 1, hy - 1, "blue_hi")
    cv.rect(int(hx_) - 1, int(hy) - 1, int(hx_) + 1, int(hy) + 1, "skin")
    cv.put(hx_ + 1, hy + 1, "skin_dk")


def sword(cv, hx_, hy, ang_deg):
    """Espada curta. (hx_,hy) = centro da mao. ang: -90 = para cima."""
    a = math.radians(ang_deg)
    d = (math.cos(a), math.sin(a))
    p = (-d[1], d[0])  # perpendicular
    # pomo
    cv.put(hx_ - d[0] * 2.5, hy - d[1] * 2.5, "gold_dk")
    # guarda
    gx, gy = hx_ + d[0] * 1.5, hy + d[1] * 1.5
    cv.line(gx - p[0] * 2.5, gy - p[1] * 2.5, gx + p[0] * 2.4, gy + p[1] * 2.4, "gold")
    cv.put(gx + p[0] * 2.4, gy + p[1] * 2.4, "gold_dk")
    # lamina: duas linhas paralelas, a mais perto da luz (cima-esq) clara
    s = 1 if (p[0] + p[1]) < 0 else -1
    for i in range(1, 9):
        t = i
        cx, cy = gx + d[0] * t, gy + d[1] * t
        cv.put(cx + p[0] * 0.5 * s - 0.5 * abs(p[0]) * 0, cy + p[1] * 0.5 * s, "blade_hi")
        cv.put(cx - p[0] * 0.5 * s, cy - p[1] * 0.5 * s, "blade_dk" if i > 1 else "blade")
    cv.put(gx + d[0] * 9.2, gy + d[1] * 9.2, "blade_hi")


def swoosh(cv, cx, cy, r, a0, a1):
    """Rastro branco do golpe (arco), sem contorno."""
    for i in range(40):
        a = math.radians(a0 + (a1 - a0) * i / 39)
        for rr, c in ((r, "swoosh"), (r - 1, "swoosh2")):
            x, y = int(cx + math.cos(a) * rr), int(cy + math.sin(a) * rr)
            if 0 <= x < W and 0 <= y < H:
                cv.fx[(x, y)] = C[c]


def shield_front(cv, cx, cy):
    def sh(dx, dy):
        r = dx * dx + dy * dy
        if r > 0.68:
            return "steel_mid" if dx + dy > 0 else "steel"
        if r < 0.08:
            return "steel_hi" if dx + dy < 0 else "steel"
        return lit(dx, dy, "wood_hi", "wood", "wood_dk")
    cv.ellipse(cx, cy, 5.2, 5.2, sh)
    xi = int(cx)
    for y in range(int(cy) - 4, int(cy) + 5):
        if cv.px.get((xi, y)) in (C["wood"], C["wood_hi"]):
            cv.put(xi, y, "wood_dk")
    cv.put(xi, int(cy), "steel_hi")


def shield_back(cv, cx, cy):
    """Escudo visto de tras/de lado: oval estreito, madeira escura com aro."""
    def sh(dx, dy):
        if dx * dx + dy * dy > 0.6:
            return "steel" if dx < 0 else "steel_mid"
        return "wood_dk" if dx > -0.2 else "wood"
    cv.ellipse(cx, cy, 2.8, 5.2, sh)
    cv.rect(int(cx) - 1, int(cy) - 1, int(cx) + 1, int(cy) - 1, "belt")  # alca


def head_front(cv, b, look=1):
    """look: deslocamento do rosto para a direita (3/4)."""
    cv.ellipse(16, 12.5 + b, 7, 5.5, lambda dx, dy: lit(dx, dy, "skin_hi", "skin", "skin_dk"))
    for ex in (12 + look, 18 + look):
        cv.rect(ex, 13 + b, ex + 1, 14 + b, "eye")
        cv.put(ex, 13 + b, "eye_hi")
    cv.put(11 + look, 15 + b, "blush")
    cv.put(20 + look, 15 + b, "blush")
    cv.put(15 + look, 16 + b, "skin_dk")
    cv.put(16 + look, 16 + b, "skin_dk")
    helmet(cv, b)
    cv.rect(15 + look, 12 + b, 16 + look, 13 + b, "steel_mid")  # protetor de nariz


def head_back(cv, b):
    cv.ellipse(16, 12.5 + b, 7, 5.5, lambda dx, dy: lit(dx, dy, "hair", "hair", "hair_dk"))
    for x in (12, 15, 18):  # mechas
        cv.put(x, 15 + b, "hair_dk")
        cv.put(x + 1, 16 + b, "hair_dk")
    cv.rect(14, 17 + b, 17, 17 + b, "skin_dk")  # nuca
    helmet(cv, b)


def helmet(cv, b):
    cv.ellipse(16, 9 + b, 7.6, 6,
               lambda dx, dy: None if dy > 0.35 else
               lit(dx, dy, "steel_hi", "steel", "steel_mid", "steel_dk"))
    cv.rect(8, 11 + b, 23, 11 + b, "steel_mid")
    cv.rect(8, 11 + b, 10, 11 + b, "steel")
    cv.rect(21, 11 + b, 23, 11 + b, "steel_dk")
    cv.rect(15, 4 + b, 16, 10 + b, "steel")
    cv.rect(15, 4 + b, 15, 9 + b, "steel_hi")
    cv.put(11, 6 + b, "steel_hi")
    cv.put(12, 5 + b, "steel_hi")


# ---------------------------------------------------------------- pose

REST_ANG = -90


def pose_img(view, b=0, lift_l=0, lift_r=0, sq=0, hand=None, ang=REST_ANG,
             shield_dy=0, slash=None):
    """view 'se' (frente) ou 'ne' (costas). hand = (x,y) da mao da espada."""
    cv = Canvas()
    if view == "se":
        hand = hand or (6.0, 21.0)
        legs(cv, lift_l, lift_r, sq)
        tunic(cv, b, front=True)
        sword_behind = ang < -100  # erguida atras da cabeca
        if sword_behind:
            sword(cv, hand[0], hand[1] + b, ang)
        head_front(cv, b, look=1)
        arm(cv, 9.5, 18 + b, hand[0], hand[1] + b)
        if not sword_behind:
            sword(cv, hand[0], hand[1] + b, ang)
        shield_front(cv, 22.5, 21 + b + shield_dy)
    else:  # costas: espada a direita da tela, escudo a esquerda
        hand = hand or (26.0, 21.0)
        legs(cv, lift_l, lift_r, sq)
        shield_back(cv, 9.5, 20 + b + shield_dy)
        tunic(cv, b, front=False)
        # vista de costas: espada atras do corpo quando abaixada
        sword(cv, hand[0], hand[1] + b, ang)
        arm(cv, 22.5, 18 + b, hand[0], hand[1] + b)
        head_back(cv, b)
    if slash:
        swoosh(cv, *slash)
    return cv.image()


def mirror_ang(a):
    return 180 - a


# ---------------------------------------------------------------- animacoes

def anim_parado(view):
    return [pose_img(view, b=b) for b in (0, 0, 1, 1)]


def anim_andar(view):
    hx0 = 6.0 if view == "se" else 26.0
    seq = [  # (bob, lift_l, lift_r, mao_dy, escudo_dy)
        (0, 1, 0, -1, 1),
        (1, 0, 0, 0, 0),
        (0, 0, 1, 1, -1),
        (1, 0, 0, 0, 0),
    ]
    return [pose_img(view, b=b, lift_l=l, lift_r=r, hand=(hx0, 21 + hd), shield_dy=sd)
            for b, l, r, hd, sd in seq]


def anim_atacar(view):
    if view == "se":
        seq = [  # (bob, mao, angulo, rastro)
            (0, (6.0, 16.0), -130, None),
            (1, (9.0, 21.0), -12, (9, 22, 9, -70, -5)),
            (1, (11.0, 22.0), 35, (9, 22, 9, -30, 50)),
            (0, (6.0, 21.0), REST_ANG, None),
        ]
    else:
        seq = [
            (0, (26.0, 16.0), mirror_ang(-130), None),
            (1, (23.0, 21.0), mirror_ang(-12), (23, 22, 9, -110, -175)),
            (1, (21.0, 22.0), mirror_ang(35), (23, 22, 9, -150, -230)),
            (0, (26.0, 21.0), REST_ANG, None),
        ]
    return [pose_img(view, b=b, hand=h, ang=a, slash=s) for b, h, a, s in seq]


def shadow_layer(scale=1.0, alpha=70):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(26, 32):
        for x in range(W):
            dx, dy = (x + .5 - 16) / (8 * scale), (y + .5 - 29.5) / (2.2 * scale)
            if dx * dx + dy * dy <= 1:
                im.putpixel((x, y), (0, 0, 0, alpha))
    return im


def flash(im, amt=0.6):
    out = im.copy()
    px = out.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = (int(r + (255 - r) * amt), int(g + (255 - g) * amt),
                            int(b + (255 - b) * amt), a)
    return out


def fallen(im, deg, squash, view):
    """Gira o boneco em torno dos pes e achata (perspectiva do chao)."""
    sgn = 1 if view == "se" else -1  # cai para tras
    big = Image.new("RGBA", (W * 3, H * 3), (0, 0, 0, 0))
    big.alpha_composite(im, (W, H))
    pivot = (W + 16, H + 28)
    rot = big.rotate(sgn * deg, resample=Image.NEAREST, center=pivot)
    bbox = rot.getbbox()
    piece = rot.crop(bbox)
    nh = max(1, int(round(piece.height * squash)))
    piece = piece.resize((piece.width, nh), Image.NEAREST)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x = (W - piece.width) // 2 - sgn * 2
    out.alpha_composite(piece, (max(0, min(W - piece.width, x)), 29 - nh))
    return out


def anim_morrer(view):
    base = pose_img(view)
    hit = pose_img(view, b=1, sq=1, shield_dy=1)
    kneel = pose_img(view, b=3, sq=3, shield_dy=2)
    f = []
    f.append(flash(hit))
    f.append(kneel)
    f.append(fallen(kneel, 50, 0.8, view))
    f.append(fallen(base, 90, 0.55, view))
    last = fallen(base, 90, 0.55, view)
    a = last.split()[3].point(lambda v: v // 2)
    last.putalpha(a)
    f.append(last)
    return f


ANIMS = {
    "parado": (anim_parado, 4, True),
    "andar": (anim_andar, 8, True),
    "atacar": (anim_atacar, 10, False),
    "morrer": (anim_morrer, 8, False),
}
DIRS = {"sudeste": ("se", False), "sudoeste": ("se", True),
        "nordeste": ("ne", False), "noroeste": ("ne", True)}


def with_shadow(frames, name):
    out = []
    for i, fr in enumerate(frames):
        sc = 1.0
        if name == "morrer":
            sc = [1.0, 1.0, 1.1, 1.2, 1.2][i]
        s = shadow_layer(sc, 35 if (name == "morrer" and i == 4) else 70)
        s.alpha_composite(fr)
        out.append(s)
    return out


def main():
    out_dir = os.path.join(ROOT, "assets", "tropas", "soldado")
    prev_dir = os.path.join(ROOT, "assets", "_preview")
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(prev_dir, exist_ok=True)

    all_frames = {}
    for aname, (fn, fps, loop) in ANIMS.items():
        cache = {}
        for dname, (view, flip) in DIRS.items():
            if view not in cache:
                cache[view] = with_shadow(fn(view), aname)
            frames = cache[view]
            if flip:
                frames = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in frames]
            strip = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
            for i, f in enumerate(frames):
                strip.alpha_composite(f, (i * W, 0))
            strip.save(os.path.join(out_dir, f"{aname}_{dname}.png"))
            all_frames[(aname, dname)] = frames

    # remove o arquivo do teste antigo (substituido por parado_sudeste)
    old = os.path.join(out_dir, "parado_sul.png")
    if os.path.exists(old):
        os.remove(old)

    # folha de previa: linhas = animacao x direcao, ampliada 5x
    BG = (40, 40, 48, 255)
    rows = [(a, d) for a in ANIMS for d in DIRS]
    sheet = Image.new("RGBA", (W * 5 + 8, len(rows) * (H + 2)), BG)
    for r, key in enumerate(rows):
        for i, f in enumerate(all_frames[key]):
            sheet.alpha_composite(f, (4 + i * W, r * (H + 2)))
    sheet = sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)
    sheet.save(os.path.join(prev_dir, "soldado_folha.png"))

    # GIF animado em cima da grama: 4 direcoes lado a lado, todas as animacoes em sequencia
    grama = Image.open(os.path.join(ROOT, "assets", "tiles", "grama", "grama.png")).convert("RGBA")
    gif_frames, durations = [], []
    for aname, (fn, fps, loop) in ANIMS.items():
        n = len(all_frames[(aname, "sudeste")])
        reps = 3 if loop else 1
        for rep in range(reps):
            for i in range(n):
                fr = Image.new("RGBA", (4 * 44 + 8, 52), BG)
                for k, d in enumerate(["sudoeste", "sudeste", "noroeste", "nordeste"]):
                    x = 8 + k * 44
                    fr.alpha_composite(grama, (x, 18))
                    fr.alpha_composite(all_frames[(aname, d)][i], (x, 2))
                gif_frames.append(fr.resize((fr.width * 5, fr.height * 5), Image.NEAREST).convert("RGB"))
                durations.append(int(1000 / fps))
        if not loop:
            durations[-1] = 700
    gif_frames[0].save(os.path.join(prev_dir, "soldado_animado.gif"), save_all=True,
                       append_images=gif_frames[1:], duration=durations, loop=0)
    print("ok", len(all_frames), "tiras")


if __name__ == "__main__":
    main()
