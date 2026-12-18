import numpy as np, math
from PIL import Image
W=24; GY=21; CX=11
OUTC=(29,23,36)
def hx(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
class S:
    def __init__(s): s.a=np.zeros((W,W,4),np.uint8)
    def p(s,x,y,c):
        x,y=int(round(x)),int(round(y))
        if 0<=x<W and 0<=y<W: s.a[y,x]=(*hx(c),255)
    def rect(s,x0,y0,w,h,c):
        for y in range(y0,y0+h):
            for x in range(x0,x0+w): s.p(x,y,c)
    def ell(s,cx,cy,rx,ry,c,shade=None,hi=None):
        for y in range(int(cy-ry)-1,int(cy+ry)+2):
            for x in range(int(cx-rx)-1,int(cx+rx)+2):
                d=((x-cx)/rx)**2+((y-cy)/ry)**2
                if d<=1.0:
                    col=c
                    if shade and (x-cx)/rx+(y-cy)/ry>0.75: col=shade
                    if hi and (x-cx)/rx+(y-cy)/ry<-1.0: col=hi
                    s.p(x,y,col)
    def outline(s):
        m=s.a[:,:,3]>0; pad=np.pad(m,1)
        nb=pad[:-2,1:-1]|pad[2:,1:-1]|pad[1:-1,:-2]|pad[1:-1,2:]
        s.a[nb&~m]=(*OUTC,255); return s
    def img(s): return Image.fromarray(s.a,'RGBA')
# ---------------- character definitions ----------------
CH={
 'goblin':dict(skin='#86B84C',skin_d='#5E8C36',skin_h='#B4DB72',cloth='#8A5A34',cloth_d='#6B4226',leg='#5E8C36',
               eyes='#E8453A',ears=True,head=(5,4.2),weapon='dagger',helm=None,hair=None,belt='#4A2E1A'),
 'esqueleto':dict(skin='#E9E2CC',skin_d='#B9B09A',skin_h='#FFFDF2',cloth='#D6CDB5',cloth_d='#A89F88',leg='#D6CDB5',
               eyes='#1D1724',ears=False,head=(4.6,4.2),weapon='sword_rust',helm=None,hair=None,ribs=True,belt=None,socket=True),
 'arqueiro':dict(skin='#F2C9A0',skin_d='#D39E76',skin_h='#FFE2C4',cloth='#3F6FD1',cloth_d='#2D52A3',leg='#5A3A22',
               eyes='#1D1724',ears=False,head=(4.6,4.2),weapon='bow',helm=None,hood=('#3D66C2','#2A4C99'),belt='#6B4226'),
 'mago':dict(skin='#F2C9A0',skin_d='#D39E76',skin_h='#FFE2C4',cloth='#4A4FC0',cloth_d='#363A94',leg='#363A94',
               eyes='#1D1724',ears=False,head=(4.6,4.2),weapon='staff',helm=None,hat=('#4A4FC0','#363A94','#F2C14E'),robe=True,belt='#F2C14E'),
 'ogro':dict(skin='#8FA67A',skin_d='#6C8259',skin_h='#B2C79C',cloth='#7A5A3A',cloth_d='#5E4428',leg='#6C8259',
               eyes='#1D1724',ears=True,head=(6.2,5.2),weapon='club',helm=None,belt='#3B2A20',bw=12,bh=8,lw=3,lh=5,aw=2,ah=6,size=32),
 'heroi':dict(skin='#F2C9A0',skin_d='#D39E76',skin_h='#FFE2C4',cloth='#2E4A9E',cloth_d='#22377A',leg='#4A3020',
               eyes='#1D1724',ears=False,head=(4.6,4.2),weapon='hero_sword',helm=None,hair=('#6B3A1E','#4E2914'),circlet='#F2C14E',
               belt='#F2C14E',cape=('#C0392B','#8E2A20'),trim='#F2C14E',golpes=True),
 'soldado':dict(skin='#F2C9A0',skin_d='#D39E76',skin_h='#FFE2C4',cloth='#3F6FD1',cloth_d='#2D52A3',leg='#5A3A22',
               eyes='#1D1724',ears=False,head=(4.6,4.2),weapon='sword',helm=('#B8BCC8','#8A8FA0','#E6E9F0'),hair=None,belt='#6B4226',shield=True),
}
def weapon(s,kind,x,y,pose):
    # pose: 'rest','up','swing','down'
    if kind=='bow':
        wood='#8A5A34'
        if pose=='swing':
            for i in range(-3,4): s.p(x+ (1 if abs(i)<2 else 0),y+i,wood)
            for i in range(5): s.p(x+3+i,y,'#E6E1D3')
            s.p(x+8,y,'#C9CDD8')
        else:
            for i in range(-3,4): s.p(x+ (1 if abs(i)<2 else 0),y+i-(1 if pose=='up' else 0),wood)
            for i in range(-3,4): s.p(x-0,y+i-(1 if pose=='up' else 0),'#E6E1D3') if pose=='up' and abs(i)==3 else None
            if pose=='up':
                for i in range(4): s.p(x-1+i,y-1,'#E6E1D3')
        return
    if kind=='staff':
        yo={'rest':0,'up':-2,'swing':-1,'down':1}[pose]
        for i in range(8): s.p(x,y+3-i+yo,'#7A4E2C')
        s.p(x,y-5+yo,'#7FE7F2'); s.p(x,y-6+yo,'#C8FAFF'); s.p(x-1,y-5+yo,'#4FB8D6'); s.p(x+1,y-5+yo,'#4FB8D6')
        if pose=='swing':
            for (dx,dy) in ((2,-6),(3,-4),(4,-7),(5,-5)): s.p(x+dx,y+dy+yo,'#C8FAFF')
        return
    if kind=='club':
        yo={'rest':0,'up':-5,'swing':0,'down':2}[pose]
        if pose=='swing':
            for i in range(7): s.p(x+1+i,y-1+ (i//4),'#8A5A34'); s.p(x+1+i,y+ (i//4),'#6B4226')
            s.rect(x+6,y-2,3,4,'#8A5A34'); return
        for i in range(7): s.p(x,y-i+yo,'#8A5A34'); s.p(x+1,y-i+yo,'#6B4226')
        s.rect(x-1,y-9+yo,4,4,'#8A5A34'); s.p(x,y-9+yo,'#A8744A'); return
    blade={'dagger':'#C9CDD8','sword':'#DDE1EA','sword_rust':'#B07A4A','hero_sword':'#EEF1F7'}[kind]
    hilt='#F2C14E' if kind=='hero_sword' else '#6B4226'
    L=3 if kind=='dagger' else (6 if kind=='hero_sword' else 5)
    if pose=='h1':   # golpe horizontal: espada atras, do outro lado do corpo
        s.p(x-8,y-2,hilt); [s.p(x-9-i//2,y-3-i,blade) for i in range(L)]; return
    if pose=='h2':   # meio do giro: espada para a frente (encurtada)
        s.p(x,y+1,hilt); [s.p(x-1+i//2,y+2+i//2,blade) for i in range(L-1)]; return
    if pose=='h3':   # fim do giro: espada esticada para o lado
        s.p(x+1,y,hilt); [s.p(x+2+i,y,blade) for i in range(L+1)]; return
    if pose=='v1':   # golpe vertical: espada bem alta acima da cabeca
        s.p(x-1,y-5,hilt); [s.p(x-1,y-6-i,blade) for i in range(L)]; return
    if pose=='v2':   # descendo na diagonal
        s.p(x+1,y-3,hilt); [s.p(x+2+i,y-4-i//2,blade) for i in range(L)]; return
    if pose=='v3':   # fim: espada cravada para baixo, na frente
        s.p(x+1,y+1,hilt); [s.p(x+2,y+2+i,blade) for i in range(L-1)]; return
    if pose=='rest':
        s.p(x,y,hilt); [s.p(x,y-1-i,blade) for i in range(L)]
    elif pose=='up':
        s.p(x+1,y-3,hilt); [s.p(x+1,y-4-i,blade) for i in range(L)]
    elif pose=='swing':
        s.p(x+1,y,hilt); [s.p(x+2+i,y-0+ (i//3),blade) for i in range(L)]
    elif pose=='down':
        s.p(x,y+1,hilt); [s.p(x+1+i,y+2+i//2,blade) for i in range(L)]
def build(name,facing='front',legs=(0,0),bob=0,pose='rest',lean=0):
    d=CH[name]; s=S(); cx=CX+lean
    hx_,hy_=d['head']
    lw=d.get('lw',2); lh=d.get('lh',4); bw=d.get('bw',7); bh=d.get('bh',5)
    by=GY-lh  # leg top
    for i,(lx,off) in enumerate(((cx-lw,legs[0]),(cx+1,legs[1]))):
        sx=(-1 if i==0 else 1) if off<0 else 0
        s.rect(lx+sx,by,lw,lh+off,d['leg'])
        if name=='esqueleto': s.p(lx,by+1+off,'#B9B09A')
    body_y=GY-lh-bh+bob
    # weapon behind when back view
    bx0=cx-bw//2; wx=bx0+bw+d.get('aw',1); wy=body_y+3
    if facing=='back': weapon(s,d['weapon'],wx,wy,pose)
    # cape
    if d.get('cape') and facing=='front':
        c1,c2=d['cape']
        s.rect(cx-bw//2-1,body_y,1,bh+lh-1,c2); s.rect(cx+bw//2+1,body_y,1,bh+lh-1,c2)
    # body
    bx0=cx-bw//2
    s.rect(bx0,body_y,bw,bh,d['cloth']); s.rect(bx0+bw-2,body_y,2,bh,d['cloth_d'])
    if d.get('robe'): s.rect(bx0-1,body_y+bh-2,bw+2,2+lh,d['cloth']); s.rect(bx0+bw-1,body_y+bh-2,2,2+lh,d['cloth_d'])
    if d.get('ribs'):
        for yy in (body_y+1,body_y+3): s.rect(cx-2,yy,5,1,'#8F8775')
        s.rect(cx,body_y,1,5,'#8F8775')
    if d.get('belt'): s.rect(bx0,body_y+bh-2,bw,1,d['belt'])
    if d.get('trim') and facing=='front': s.rect(cx,body_y,1,bh-2,d['trim'])
    if d.get('cape') and facing=='back':
        c1,c2=d['cape']
        s.rect(bx0-1,body_y,bw+2,bh+lh-1,c1); s.rect(bx0+bw-1,body_y,2,bh+lh-1,c2)
        for x in range(bx0-1,bx0+bw+1,2): s.p(x,body_y+bh+lh-2,c2)
    aw=d.get('aw',1); ah=d.get('ah',3)
    s.rect(bx0-aw,body_y+1,aw,ah,d['skin']); s.rect(bx0+bw,body_y+1,aw,ah,d['skin_d'])
    # head
    hcx=cx+ (0.5 if facing=='front' else 0); hcy=body_y-d['head'][1]+0.2
    if d['ears']:
        for side in (-1,1):
            for i in range(3): s.p(hcx+side*(hx_+i),hcy-1-i*0.5+ (1 if i==2 else 0),d['skin'] if side<0 else d['skin_d'])
            s.p(hcx+side*(hx_+1),hcy,d['skin_d'])
    s.ell(hcx,hcy,hx_,hy_,d['skin'],d['skin_d'],d['skin_h'])
    if d.get('hair'):
        h1,h2=d['hair']
        for y in range(int(hcy-hy_)-1,int(hcy+(hy_ if facing=='back' else -2))+1):
            for x in range(int(hcx-hx_)-1,int(hcx+hx_)+2):
                if ((x-hcx)/hx_)**2+((y-hcy)/hy_)**2<=1.08: s.p(x,y,h2 if x>hcx+1 else h1)
        for (dx,dy) in ((-3,-5),(-1,-6),(1,-6),(3,-5)): s.p(hcx+dx,hcy+dy,h1)
        if facing=='front': s.p(hcx-hx_,hcy-1,h1); s.p(hcx-hx_,hcy,h1); s.p(hcx+hx_,hcy-1,h2)
        if d.get('circlet'):
            for x in range(int(hcx-hx_),int(hcx+hx_)+1): s.p(x,hcy-2,d['circlet'])
            if facing=='front': s.p(hcx,hcy-2,'#7FE7F2')
    if d['helm']:
        c1,c2,c3=d['helm']
        for y in range(int(hcy-hy_)-1,int(hcy)):
            for x in range(int(hcx-hx_)-1,int(hcx+hx_)+2):
                if ((x-hcx)/hx_)**2+((y-hcy)/hy_)**2<=1.05: s.p(x,y,c2 if x>hcx+1 else c1)
        s.p(hcx-2,hcy-3,c3); s.p(hcx-1,hcy-4,c3)
        s.rect(int(hcx-hx_),int(hcy),int(2*hx_)+1,1,c2)  # brim
    if d.get('hood'):
        c1,c2=d['hood']
        for y in range(int(hcy-hy_)-1,int(hcy+hy_)+1):
            for x in range(int(hcx-hx_)-1,int(hcx+hx_)+2):
                e=((x-hcx)/hx_)**2+((y-hcy)/hy_)**2
                inner=((x-hcx)/(hx_-1.6))**2+((y-hcy-1.2)/(hy_-1.8))**2
                if e<=1.08 and (facing=='back' or inner>1 or y<hcy-1.5): s.p(x,y,c2 if x>hcx+1 else c1)
        s.p(hcx+hx_-1,hcy-hy_-1,c1); s.p(hcx+hx_,hcy-hy_,c1)
    if d.get('hat'):
        c1,c2,c3=d['hat']; base=int(hcy-hy_+2)
        s.rect(int(hcx-hx_-1),base,int(2*hx_)+3,1,c2)
        for i in range(7):
            w=max(1,int(hx_-i*0.8)); y=base-1-i
            for x in range(int(hcx-w),int(hcx+w)+1): s.p(x+ (i//3),y,c2 if x>hcx else c1)
        s.p(hcx-1,base-3,c3); s.p(hcx+2,base-5,c3)
    if facing=='front':
        ex=int(round(hcx)); ey=int(round(hcy))+1
        if d.get('socket'):
            s.rect(ex-2,ey-1,2,2,'#1D1724'); s.rect(ex+1,ey-1,2,2,'#1D1724'); s.p(ex,ey+2,'#8F8775'); s.p(ex+1,ey+2,'#8F8775')
        else:
            s.p(ex-1,ey,d['eyes']); s.p(ex+2,ey,d['eyes'])
            if name=='goblin': s.p(ex,ey+2,'#F2E6C8'); s.p(ex+1,ey+2,'#3A2A1A')
            if name=='ogro':
                s.rect(ex-1,ey+2,4,1,'#3A2A1A'); s.p(ex-1,ey+1,'#F2E6C8'); s.p(ex+2,ey+1,'#F2E6C8')
    else:
        # back of head
        if d.get('hood'):
            pass
        elif d.get('hair'):
            pass
        elif d.get('hat'):
            for y in range(int(hcy-1),int(hcy+hy_)+1):
                for x in range(int(hcx-hx_),int(hcx+hx_)+1):
                    if ((x-hcx)/hx_)**2+((y-hcy)/hy_)**2<=1: s.p(x,y,'#C9C3B8' if x<=hcx+1 else '#A39D92')
        else:
            s.rect(int(hcx-2),int(hcy+1),5,2,d['skin_d'])
    if facing=='front':
        weapon(s,d['weapon'],wx,wy,pose)
        if d.get('shield'):
            s.ell(cx-4,body_y+3,2,2.4,'#8A5A34','#6B4226'); s.p(cx-4,body_y+3,'#C9CDD8')
    return s.outline().img()
# ---------------- animations ----------------
def anims(name,facing):
    A={}
    A['parado']=[build(name,facing),build(name,facing,bob=1)]
    A['andar']=[build(name,facing,legs=(-1,0),bob=0),build(name,facing,bob=1),build(name,facing,legs=(0,-1)),build(name,facing,bob=1)]
    A['atacar']=[build(name,facing,pose='up',lean=-1),build(name,facing,pose='swing',lean=1),build(name,facing,pose='down')]
    if CH[name].get('golpes'):
        A['golpe_horizontal']=[build(name,facing,pose='h1',lean=-1),build(name,facing,pose='h2'),build(name,facing,pose='h3',lean=1),build(name,facing,pose='h3',lean=1,bob=1)]
        A['golpe_vertical']=[build(name,facing,pose='v1',bob=-1),build(name,facing,pose='v2'),build(name,facing,pose='v3',lean=1,bob=1),build(name,facing,pose='v3',lean=1,bob=1)]
    st=build(name,facing)
    flash=np.array(st).copy(); m=flash[:,:,3]>0; flash[m,:3]=(255,255,255)
    hit=Image.fromarray(flash,'RGBA')
    def place(im):
        bb=im.getbbox(); c=im.crop(bb); o=Image.new('RGBA',(W,W))
        o.alpha_composite(c,(max(0,(W-c.width)//2),GY+1-c.height)); return o
    fall=place(st.rotate(-35,resample=Image.NEAREST,expand=True))
    lie=place(st.rotate(-90,resample=Image.NEAREST,expand=True))
    fade=lie.copy(); fa=np.array(fade); fa[:,:,3]=(fa[:,:,3]*0.45).astype(np.uint8); fade=Image.fromarray(fa,'RGBA')
    A['morrer']=[hit,fall,lie,fade]
    return A
DIRS={'sudeste':('front',False),'sudoeste':('front',True),'nordeste':('back',False),'noroeste':('back',True)}
import os
OUT=os.path.join(os.path.dirname(__file__),'..','assets','tropas_mini'); os.makedirs(OUT,exist_ok=True)
allf={}
# Arte recebida pronta (nao sai deste script): nunca gravar por cima. Ver assets/LISTA.md.
PRONTOS={'goblin'}
for name in CH:
    if name in PRONTOS: continue
    W=CH[name].get('size',24); GY=W-3; CX=W//2-1
    os.makedirs(f'{OUT}/{name}',exist_ok=True)
    rows=[]
    for anim in ['parado','andar','atacar','morrer']+(['golpe_horizontal','golpe_vertical'] if CH[name].get('golpes') else []):
        for dname,(fac,mir) in DIRS.items():
            fr=anims(name,fac)[anim]
            if mir: fr=[f.transpose(Image.FLIP_LEFT_RIGHT) for f in fr]
            strip=Image.new('RGBA',(W*len(fr),W))
            for i,f in enumerate(fr): strip.alpha_composite(f,(i*W,0))
            strip.save(f'{OUT}/{name}/{anim}_{dname}.png'); rows.append(strip)
            allf[(name,anim,dname)]=fr
    sheet=Image.new('RGBA',(W*4,W*len(rows)))
    for i,r in enumerate(rows): sheet.alpha_composite(r,(0,i*W))
    sheet.save(f'{OUT}/{name}/folha.png')
import pickle; pickle.dump({k:[np.array(f) for f in v] for k,v in allf.items()},open(f'{OUT}/frames.pkl','wb'))
print('ok')
