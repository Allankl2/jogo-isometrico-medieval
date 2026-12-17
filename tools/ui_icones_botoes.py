import numpy as np
from PIL import Image
OUT=(29,23,36)
def hx(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def make(draw, contorno_forte=False):
    a=np.zeros((32,32,4),np.uint8)
    def p(x,y,c):
        if 0<=x<32 and 0<=y<32: a[y,x]=(*hx(c),255)
    def r(x,y,w,h,c):
        for yy in range(y,y+h):
            for xx in range(x,x+w): p(xx,yy,c)
    draw(p,r)
    m=a[:,:,3]>0; pad=np.pad(m,1)
    nb=pad[:-2,1:-1]|pad[2:,1:-1]|pad[1:-1,:-2]|pad[1:-1,2:]
    a[nb&~m]=(*OUT,255)
    # second outline ring for readability over the map
    m2=a[:,:,3]>0; pad=np.pad(m2,1)
    nb=pad[:-2,1:-1]|pad[2:,1:-1]|pad[1:-1,:-2]|pad[1:-1,2:]
    # contorno_forte: segundo anel opaco (para icones claros e finos, como as espadas)
    a[nb&~m2]=(29,23,36,255 if contorno_forte else 110)
    return Image.fromarray(a,'RGBA')
def martelo(p,r):
    # cabo
    r(14,12,4,18,'#A8744A'); r(16,12,2,18,'#8A5A34'); r(14,28,4,2,'#6B4226')
    for y in (16,20,24): r(14,y,4,1,'#6B4226')
    # cabeça de aço
    r(5,4,22,9,'#B8BDC9'); r(5,4,22,2,'#E6E9F0'); r(5,11,22,2,'#7D8494')
    r(5,4,3,9,'#9AA0AE'); r(24,4,3,9,'#9AA0AE')
    r(13,6,6,5,'#C9CDD8')
    p(7,5,'#FFFFFF'); p(8,5,'#FFFFFF')
def espadas(p,r):
    for flip in (False,True):
        for i in range(17):
            x=6+i if not flip else 25-i; y=4+i
            d=1 if not flip else -1
            # lamina de 3 px: fio claro, meio e sombra (mais grossa para ler sobre o mapa)
            p(x-d,y,'#FFFFFF'); p(x,y,'#E6E9F0'); p(x+d,y,'#8C93A3')
        # guarda e cabo
        gx= 22 if not flip else 9
        for k in range(-3,4): p(gx+k, 21-k if not flip else 21+k ,'#F2C14E')
        for i in range(4):
            x=(23+i) if not flip else (8-i); y=23+i
            p(x,y,'#8A5A34')
        p((27 if not flip else 4),27,'#F2C14E')
def bandeira(p,r):
    r(7,3,2,27,'#6B4226'); r(7,2,2,1,'#F2C14E')
    for y in range(4,17):
        w=19 - (abs(y-10)//3)
        for x in range(9,9+w):
            wave=(x+y)%6==0
            p(x,y,'#C23B2E' if not wave else '#A32E23')
    r(12,7,5,5,'#F2C14E'); p(14,9,'#C23B2E')
for nome,f,forte in [('construir',martelo,False),('tropas',espadas,True),('atacar',bandeira,False)]:
    im=make(f,forte); im.save(f'assets/ui/icones/{nome}.png')
