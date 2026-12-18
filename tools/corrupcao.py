"""Biomas da rua (fora da base): terra seca perto do portao e corrupcao roxa longe dele.
Gera, a partir da arte que ja existe (tiles do PixelLab, arvore e pedra), as versoes:
  assets/tiles/rua/   (32x32, mesmo formato dos tiles da base)
    terra_roxa_meio.png  chao do nivel 1: terra com grama roxa invadindo (metade dos pixels)
    grama_roxa.png       chao do nivel 2: corrupcao total
    estrada.png          caminho no nivel 0 (terra mais escura, para aparecer sobre a terra)
    estrada_meio.png     caminho no nivel 1
    estrada_roxa.png     caminho no nivel 2
    agua_meio.png, agua_roxa.png
  assets/natureza/arvore_seca/arvore_seca.png    (niveis 0 e 1)
  assets/natureza/arvore_roxa/arvore_roxa.png    (nivel 2)
  assets/natureza/pedra_roxa/pedra_roxa.png      (nivel 2)
Nivel 0 do chao usa o proprio tiles/terra. Rode na pasta game/: python tools/corrupcao.py
"""
import os
import numpy as np
from PIL import Image

def recolorir(im, modo):
    """Verde -> roxo da corrupcao; marrom -> terra cinza-arroxeada (estilo Terraria)."""
    a=np.asarray(im.convert('RGBA')).astype(np.float32)/255
    rgb=a[...,:3]; mx=rgb.max(-1); mn=rgb.min(-1); d=mx-mn+1e-6
    r,g,b=rgb[...,0],rgb[...,1],rgb[...,2]
    h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60
    s=np.where(mx>0,d/(mx+1e-6),0); v=mx
    verde=(h>45)&(h<175)&(s>0.18)
    marrom=(h>=10)&(h<=45)&(s>0.2)
    H=h.copy(); S=s.copy(); V=v.copy()
    if modo in('grama','arvore'):
        # grama/folha: roxo; o mais claro puxa para lilas
        H[verde]=272+ (v[verde]-0.5)*18
        S[verde]=np.clip(s[verde]*0.55,0,0.48)
        V[verde]=np.clip(v[verde]*0.66,0,1)
    claro=(h>35)&(h<75)&(v>0.8)
    if modo in('grama','arvore'):
        H[claro]=290; S[claro]=0.22; V[claro]=np.clip(v[claro]*0.85,0,1)
    if modo=='seca':
        # folhas secas: ocre apagado; tufo de grama vira palha
        H[verde]=34+(v[verde]-0.5)*10; S[verde]=np.clip(s[verde]*0.55,0,0.5); V[verde]=np.clip(v[verde]*0.8,0,1)
        H[claro]=40; S[claro]=0.3; V[claro]=np.clip(v[claro]*0.85,0,1)
    if modo in('terra','arvore','grama'):
        H[marrom]=285; S[marrom]=np.clip(s[marrom]*0.35,0,1); V[marrom]=v[marrom]*0.72
    c=V*S; x=c*(1-abs((H/60)%2-1)); m=V-c; hp=(H%360)/60
    out=np.zeros_like(rgb)
    for i,(rr,gg,bb) in enumerate([(c,x,0*c),(x,c,0*c),(0*c,c,x),(0*c,x,c),(x,0*c,c),(c,0*c,x)]):
        k=(hp>=i)&(hp<i+1); out[k]=np.stack([rr,gg,bb],-1)[k]
    out+=m[...,None]
    return Image.fromarray((np.concatenate([out,a[...,3:]],-1)*255).clip(0,255).astype(np.uint8),'RGBA')


def mistura(a, b, p, semente):
    """Troca uma fracao p dos pixels de a pelos de b (sempre igual para a mesma semente)."""
    rng = np.random.default_rng(semente); A = np.array(a); B = np.array(b)
    m = rng.random(A.shape[:2]) < p; A[m] = B[m]
    return Image.fromarray(A, 'RGBA')

def escurecer(im, f):
    a = np.array(im).astype(np.float32); a[..., :3] *= f
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')

if __name__ == '__main__':
    A = os.path.join(os.path.dirname(__file__), '..', 'assets')
    L = lambda p: Image.open(os.path.join(A, p)).convert('RGBA')
    grama, terra, agua = L('tiles/grama/grama.png'), L('tiles/terra/terra.png'), L('tiles/agua/agua.png')
    arv, ped = L('natureza/arvore/arvore.png'), L('natureza/pedra_grande/pedra_grande.png')
    grama_roxa = recolorir(grama, 'grama'); terra_roxa = recolorir(terra, 'terra'); agua_roxa = recolorir(agua, 'terra')
    estrada = escurecer(terra, 0.78)
    sai = {
        'tiles/rua/terra_roxa_meio.png': mistura(terra, grama_roxa, 0.5, 1),
        'tiles/rua/grama_roxa.png': grama_roxa,
        'tiles/rua/estrada.png': estrada,
        'tiles/rua/estrada_meio.png': mistura(estrada, terra_roxa, 0.5, 2),
        'tiles/rua/estrada_roxa.png': terra_roxa,
        'tiles/rua/agua_meio.png': mistura(agua, agua_roxa, 0.5, 1),
        'tiles/rua/agua_roxa.png': agua_roxa,
        'natureza/arvore_seca/arvore_seca.png': recolorir(arv, 'seca'),
        'natureza/arvore_roxa/arvore_roxa.png': recolorir(arv, 'arvore'),
        'natureza/pedra_roxa/pedra_roxa.png': recolorir(ped, 'grama'),
    }
    for p, im in sai.items():
        os.makedirs(os.path.dirname(os.path.join(A, p)), exist_ok=True); im.save(os.path.join(A, p))
    print('ok', len(sai), 'arquivos')
