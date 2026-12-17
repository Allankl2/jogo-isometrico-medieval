import numpy as np, random
from PIL import Image
random.seed(11)
W,H=64,96
img=np.zeros((H,W,4),np.uint8)
def put(x,y,c):
    if 0<=x<W and 0<=y<H: img[y,x]=(*c,255)
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def jit(c,a=8):
    r=random.randint(-a,a); return tuple(max(0,min(255,v+r)) for v in c)
cx=32; gy=84          # ground center of the tile
hw,hh=13,6.5           # footprint half sizes
Ht=40                  # wall height
# ---- walls (stone bricks)
L_lit=hexc('#C2B8A6'); L_mor=hexc('#8F8676'); R_sh=hexc('#8C8475'); R_mor=hexc('#655F54')
bricks={}
for x in range(cx-hw, cx+hw+1):
    left = x<=cx
    dx = abs(x-cx)
    ybot = gy + hh - dx/2          # bottom edge of footprint along the face
    for y in range(int(ybot-Ht), int(round(ybot))+1):
        v = ybot - y                # height above ground along face
        u = (x-(cx-hw)) if left else (cx+hw-x)
        row=int(v//4); off=(row%2)*3
        mortar = (int(v)%4==0) or ((u+off)%6==0)
        key=(left,row,(u+off)//6)
        if key not in bricks: bricks[key]=jit(L_lit if left else R_sh,7)
        c = (L_mor if left else R_mor) if mortar else bricks[key]
        # darken near ground, lighten near light corner
        if v<3: c=tuple(int(k*0.82) for k in c)
        put(x,y,c)
# corner highlight edge
for y in range(int(gy+hh-Ht), int(gy+hh)+1): put(cx,y,hexc('#D9D0BE') if y%4 else hexc('#9E9686'))
# ---- door on left face
for i in range(5):
    x=cx-7+i; yb=gy+hh-(7-i+0)/2- (abs(x-cx)-abs(x-cx))
for x in range(cx-9,cx-4):
    dx=cx-x; ybot=gy+hh-dx/2
    for y in range(int(ybot-9),int(ybot)):
        c=hexc('#6B4226') if (x-(cx-9))%2==0 else hexc('#5A361E')
        if y<ybot-8 and x in (cx-9,cx-5): continue
        put(x,y,c)
    put(x,int(ybot-9),hexc('#3A2414'))
put(cx-6,int(gy+hh-3.5-4),hexc('#E8C14A'))
# ---- arrow slits
def slit(x,yb,side):
    for y in range(yb-6,yb): put(x,y,hexc('#241814')); put(x+(1 if side=='L' else -1),y,hexc('#3B2A20'))
    put(x,yb-7,hexc('#241814'))
slit(cx-6,int(gy+hh-3-20),'L'); slit(cx+6,int(gy+hh-3-20),'R'); slit(cx-10,int(gy+hh-5-28),'L')
# ---- wooden platform (overhang)
ty=gy-Ht           # center of top at wall top
phw,phh=17,8.5
for x in range(cx-phw,cx+phw+1):
    dx=abs(x-cx); ybot=ty+phh-dx/2
    for k in range(4):
        y=int(ybot)-k
        c=hexc('#9A6A3E') if x<=cx else hexc('#76502C')
        if k==0: c=hexc('#5A3A22')
        if (x+ (0 if x<=cx else 1))%5==0 and k>0: c=tuple(int(v*0.8) for v in c)
        put(x,y,c)
# beams under platform
for x in (cx-12,cx-5,cx+5,cx+12):
    dx=abs(x-cx); y0=int(ty+phh-dx/2)+1
    for y in range(y0,y0+3): put(x,y,hexc('#5A3A22'))
# ---- pyramid roof (team blue)
rtop=ty-3; apex=(cx,rtop-22)
rhw,rhh=18,9
def tri_fill(p1,p2,p3,col_fn):
    xs=[p1[0],p2[0],p3[0]]; ys=[p1[1],p2[1],p3[1]]
    for y in range(int(min(ys)),int(max(ys))+1):
        for x in range(int(min(xs)),int(max(xs))+1):
            def s(a,b,c): return (a[0]-c[0])*(b[1]-c[1])-(b[0]-c[0])*(a[1]-c[1])
            p=(x+.5,y+.5); d1=s(p,p1,p2); d2=s(p,p2,p3); d3=s(p,p3,p1)
            if not ((d1<0 or d2<0 or d3<0) and (d1>0 or d2>0 or d3>0)): put(x,y,col_fn(x,y))
left=(cx-rhw,rtop); right=(cx+rhw,rtop); bottom=(cx,rtop+rhh); back=(cx,rtop-rhh)
BL=hexc('#5B8DEB'); BLd=hexc('#3F6FCF'); BR=hexc('#3558B0'); BRd=hexc('#24418A')
tri_fill(back,left,apex,lambda x,y: BL if (y%3) else BLd)
tri_fill(back,right,apex,lambda x,y: BR if (y%3) else BRd)
tri_fill(left,bottom,apex,lambda x,y: BL if ((y+ (x//4))%3) else BLd)
tri_fill(bottom,right,apex,lambda x,y: BR if ((y+ (x//4))%3) else BRd)
for y in range(apex[1],int(bottom[1])+1): put(cx,y,hexc('#7FA8F5'))   # ridge highlight
# ---- flag on apex
for y in range(apex[1]-10,apex[1]+1): put(cx,y,hexc('#4A3020'))
for i,row in enumerate(['XXXXXX','XXGGXX','XXXXX ','XXXX  ']):
    for j,ch in enumerate(row):
        if ch=='X': put(cx+1+j,apex[1]-10+i,hexc('#4C7FE0'))
        if ch=='G': put(cx+1+j,apex[1]-10+i,hexc('#F2C14E'))
# ---- outline
a=img[:,:,3]>0
out=img.copy()
for y in range(H):
    for x in range(W):
        if not a[y,x]:
            for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
                yy,xx=y+dy,x+dx
                if 0<=yy<H and 0<=xx<W and a[yy,xx]: out[y,x]=(42,29,26,255); break
im=Image.fromarray(out,'RGBA'); im.save('/home/claude/torre/torre_arqueiros.png')
# ---- preview on grass with soldier
A='/mnt/user-data/uploads/project/game/assets/'
g=Image.open(A+'tiles/grama/grama.png').convert('RGBA'); t=Image.open(A+'tiles/terra/terra.png').convert('RGBA')
s=Image.open(A+'tropas_mini/soldado/parado_sudeste.png').convert('RGBA').crop((0,0,24,24))
arv=Image.open(A+'natureza/arvore/arvore.png').convert('RGBA')
pv=Image.new('RGBA',(200,170),(38,36,48,255)); ox,oy=100,80
for s_ in range(6):
    for c in range(3):
        r=s_-c
        if 0<=r<3:
            x=ox+(c-r)*16; y=oy+(c+r)*8
            pv.alpha_composite(t if (c,r)==(2,1) else g,(x-16,y-16))
# tower on tile (1,1): ground center = (ox, oy+16)
pv.alpha_composite(arv,(ox-32-32+4,oy+8-52+8))
pv.alpha_composite(im,(ox-32,oy+16-gy))
pv.alpha_composite(s,(ox+20-11,oy+26-21))
pv=pv.resize((pv.width*5,pv.height*5),Image.NEAREST); pv.save('/home/claude/torre/preview.png')
im.resize((W*6,H*6),Image.NEAREST).save('/home/claude/torre/torre_6x.png')
