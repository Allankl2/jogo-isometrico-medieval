import sys; import os; sys.path.insert(0,os.path.dirname(__file__))
from pixel import *
import random, os
OUTD=os.path.join(os.path.dirname(__file__),'..','assets','construcoes','_saida'); os.makedirs(OUTD,exist_ok=True)
BLUE=('#5B8DEB','#3F6FCF','#3558B0','#24418A','#7FA8F5')
def turret(cv,cx,gy,hw=7,H=24,seed=3):
    L=cv.layer()
    rbox(L,cx,gy,hw/32,hw/32,H,stone(seed=seed,bw=5))
    rmerlons(L,cx,gy,hw/32,hw/32,H) if False else None
    ap=pyramid(L,cx,gy-H-1,hw+3,14,*BLUE[:4],ridge=BLUE[4])
    slit(L,cx-3,gy+hw/2-1.5-12,5)
    cv.add(L); return ap
# ================= CASTELO (2x2) =================
def castelo():
    cv=Canvas(128,150); cx,gy=64,118
    wa=0.86 # wall half extent in tiles
    L=cv.layer(); rbox(L,cx,gy,wa,wa,14,stone(seed=1),top='#9E9686'); rmerlons(L,cx,gy,wa,wa,14,back=True); cv.add(L)
    turret(cv,cx,gy-27,seed=4)                       # back
    K=cv.layer(); kh=0.45; KH=40
    rbox(K,cx,gy,kh,kh,KH,stone(seed=2,bw=6)); rmerlons(K,cx,gy,kh,kh,KH)
    ap=pyramid(K,cx,gy-KH-4,18,20,*BLUE[:4],ridge=BLUE[4]); flag(K,cx,int(ap[1]),10)
    # windows + banner on keep
    window(K,cx-9,face_y(cx,gy,14.4,cx-9)-22,2,4,glow=True); window(K,cx+6,face_y(cx,gy,14.4,cx+6)-22,2,4,glow=False)
    for y in range(int(gy+7-34),int(gy+7-20)):
        for x in range(cx-4,cx-1): K.put(x,y+ (cx-x)*0, hx('#3F6FCF') if x!=cx-3 else hx('#F2C14E'))
    cv.add(K)
    F=cv.layer(); rbox(F,cx,gy,wa,wa,14,stone(seed=1)); rmerlons(F,cx,gy,wa,wa,14,back=False)
    # gate on left face
    C=corners(cx,gy,wa,wa); gx=int((C['left'][0]+C['bot'][0])/2)
    door(F,cx,gy,wa*32,gx-11,7,10,arch=True)
    cv.add(F)
    turret(cv,cx-27,gy,seed=5); turret(cv,cx+27,gy,seed=6); turret(cv,cx,gy+22,seed=7)
    return cv.img
# ================= QUARTEL (2x2) =================
def quartel():
    cv=Canvas(128,128); cx,gy=60,104
    base=stone(seed=9,bw=5); up=plaster()
    mat=lambda u,v,left: base(u,v,left) if v<9 else up(u,v-9,left)
    L=cv.layer(); a=0.72
    rbox(L,cx,gy,a,a,26,mat)
    C=corners(cx,gy,a,a); gx=int((C['left'][0]+C['bot'][0])/2)
    door(L,cx,gy,a*32,gx-3,7,11)
    # windows on upper plaster
    for x in (gx-12,gx+8): window(L,x,face_y(cx,gy,a*32,x)-15,3,4)
    for x in (cx+8,cx+18): window(L,x,face_y(cx,gy,a*32,x)-15,3,4)
    # blue banners on right face
    for bx in (cx+4,cx+24):
        yb=face_y(cx,gy,a*32,bx)
        for y in range(int(yb-24),int(yb-12)):
            for i in range(3): L.put(bx+i,y+i//2,hx('#3F6FCF') if i else hx('#2F55A6'))
        L.put(bx+1,int(yb-19),hx('#F2C14E'))
    ap=pyramid(L,cx,gy-27,a*32+4,24,'#C9563F','#A8432F','#9C3A2A','#7A2B1F',ridge='#E27A5E')
    cv.add(L)
    # training dummy front-right
    D=cv.layer(); dx,dy=cx+36,gy+10
    for y in range(dy-14,dy): D.put(dx,y,hx('#6E4526'))
    for x in range(dx-4,dx+5): D.put(x,dy-10,hx('#6E4526'))
    for y in range(dy-18,dy-13):
        for x in range(dx-2,dx+3): D.put(x,y,hx('#E8C99A'))
    for y in range(dy-12,dy-4):
        for x in range(dx-2,dx+3): D.put(x,y,hx('#C9A86A') if x!=dx else hx('#B08E52'))
    cv.add(D)
    return cv.img
# ================= SERRARIA (2x2) =================
def serraria():
    cv=Canvas(128,128); cx,gy=64,104
    L=cv.layer(); hx_,hy_=cx-10,gy-6; a=0.55
    rbox(L,hx_,hy_,a,a,18,planks())
    C=corners(hx_,hy_,a,a); gx=int((C['left'][0]+C['bot'][0])/2)
    door(L,hx_,hy_,a*32,gx-3,7,11,col='#4A2E1A',col2='#3E2614')
    window(L,hx_+8,face_y(hx_,hy_,a*32,hx_+8)-11,3,3)
    pyramid(L,hx_,hy_-19,a*32+4,18,'#8A5A34','#6E4526','#6B4428','#52331C',ridge='#A8744A')
    cv.add(L)
    # log pile front-right (stack of logs along iso axis)
    P=cv.layer(); px,py=cx+22,gy+4
    rows=[(0,0),(7,-3.5),(-7,3.5),(3.5,-8),(-3.5,-4.5)]
    for (ox,oy) in rows:
        x0,y0=px+ox,py+oy
        # body (going back up-left)
        for t in range(10):
            for k in range(-2,3):
                P.put(x0-t+k*0, y0-t/2+k, hx('#8A5A34') if k<1 else hx('#6E4526'))
        for yy in range(-3,4):
            for xx in range(-3,4):
                if xx*xx+yy*yy<=9: P.put(x0+xx,y0+yy,hx('#E3B882'))
        for yy in range(-1,2):
            for xx in range(-1,2):
                if xx*xx+yy*yy<=1: P.put(x0+xx,y0+yy,hx('#B8854E'))
    cv.add(P)
    # saw blade near left
    S=cv.layer(); sx,sy=cx-36,gy+2
    for yy in range(-6,7):
        for xx in range(-6,7):
            r=xx*xx+yy*yy
            if r<=36: S.put(sx+xx,sy+yy,hx('#C9C6D2') if r>4 else hx('#6E6A7A'))
    for ang in range(0,360,45):
        import math
        S.put(sx+round(7*math.cos(math.radians(ang))),sy+round(7*math.sin(math.radians(ang))),hx('#C9C6D2'))
    for y in range(sy+6,sy+10):
        for x in range(sx-5,sx+6): S.put(x,y,hx('#6E4526'))
    cv.add(S)
    return cv.img
# ================= MURO (1x1 pieces) =================
def muro(kind):
    cv=Canvas(64,64); cx,gy=32,48
    L=cv.layer()
    if kind=='c': a,b,H=0.5,0.16,14
    elif kind=='r': a,b,H=0.16,0.5,14
    else: a,b,H=0.22,0.22,18
    rbox(L,cx,gy,a,b,H,stone(seed=12,bw=5),top='#B7AE9E'); rmerlons(L,cx,gy,a,b,H,step=3)
    cv.add(L); return cv.img
imgs={'castelo':castelo(),'quartel':quartel(),'serraria':serraria(),'muro_reto_a':muro('c'),'muro_reto_b':muro('r'),'muro_poste':muro('p')}
for k,v in imgs.items(): v.save(f'{OUTD}/{k}.png')
# sheet
from PIL import Image
sheet=Image.new('RGBA',(128*3+64*3+40,150),(38,36,48,255)); x=8
for k in ['castelo','quartel','serraria','muro_reto_a','muro_reto_b','muro_poste']:
    im=imgs[k]; sheet.alpha_composite(im,(x,150-im.height-4)); x+=im.width+6
sheet.resize((sheet.width*3,sheet.height*3),Image.NEAREST).save(f'{OUTD}/_folha.png')
print('ok')
