import numpy as np, random
from PIL import Image
OUT=(42,29,26)
def hx(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def mul(c,f): return tuple(max(0,min(255,int(v*f))) for v in c)
class Layer:
    def __init__(s,W,H): s.W,s.H=W,H; s.a=np.zeros((H,W,4),np.uint8)
    def put(s,x,y,c):
        x,y=int(x),int(y)
        if 0<=x<s.W and 0<=y<s.H: s.a[y,x]=(*c,255)
    def outline(s,col=OUT):
        m=s.a[:,:,3]>0; o=s.a.copy()
        pad=np.pad(m,1)
        nb=pad[:-2,1:-1]|pad[2:,1:-1]|pad[1:-1,:-2]|pad[1:-1,2:]
        edge=nb&~m; o[edge]=(*col,255); s.a=o; return s
class Canvas:
    def __init__(s,W,H): s.W,s.H=W,H; s.img=Image.new('RGBA',(W,H),(0,0,0,0))
    def layer(s): return Layer(s.W,s.H)
    def add(s,L,outline=True):
        if outline: L.outline()
        s.img.alpha_composite(Image.fromarray(L.a,'RGBA'))
# ---------- materials: f(u,v,side,rng) -> color ; u along face, v height
def stone(lit='#C2B8A6',sh='#8C8475',mor_l='#8F8676',mor_s='#655F54',bw=6,bh=4,seed=1):
    cache={}; rnd=random.Random(seed)
    def f(u,v,left):
        row=int(v//bh); off=(row%2)*(bw//2)
        mortar=(int(v)%bh==0) or (int(u+off)%bw==0)
        if mortar: return hx(mor_l if left else mor_s)
        k=(left,row,int(u+off)//bw)
        if k not in cache: cache[k]=rnd.randint(-7,7)
        b=hx(lit if left else sh); return tuple(max(0,min(255,c+cache[k])) for c in b)
    return f
def planks(lit='#A8744A',sh='#80552F',seam_l='#6E4526',seam_s='#55341C',pw=3):
    def f(u,v,left):
        if int(u)%pw==0: return hx(seam_l if left else seam_s)
        return hx(lit if left else sh)
    return f
def plaster(lit='#E9DDC4',sh='#C4B699',beam_l='#6E4526',beam_s='#55341C',cell=8):
    def f(u,v,left):
        if int(v)%cell in (0,) or int(u)%cell==0: return hx(beam_l if left else beam_s)
        return hx(lit if left else sh)
    return f
# ---------- geometry
def box(L,cx,gy,hw,H,mat,top=None,shade_ground=True,z=0):
    """footprint diamond half-width hw (half-height hw/2), ground center (cx,gy), raised by z"""
    hh=hw/2; gy=gy-z
    for x in range(int(cx-hw),int(cx+hw)+1):
        left=x<=cx; dx=abs(x-cx); ybot=gy+hh-dx/2
        u=(x-(cx-hw)) if left else (cx+hw-x)
        for y in range(int(round(ybot-H)),int(round(ybot))+1):
            v=ybot-y
            c=mat(u,v,left)
            if shade_ground and v<2.5: c=mul(c,0.82)
            L.put(x,y,c)
    if top:
        ty=gy-H
        for x in range(int(cx-hw),int(cx+hw)+1):
            dx=abs(x-cx); y0=ty-hh+dx/2; y1=ty+hh-dx/2
            for y in range(int(round(y0)),int(round(y1))+1): L.put(x,y,hx(top))
    # corner highlight
    for y in range(int(round(gy+hh-H)),int(round(gy+hh))+1): pass
def edge_points(cx,gy,hw,H,which):
    hh=hw/2; ty=gy-H; pts=[]
    if which=='fl': return [(x,ty+hh-(cx-x)/2) for x in range(int(cx-hw),int(cx)+1)]
    if which=='fr': return [(x,ty+hh-(x-cx)/2) for x in range(int(cx),int(cx+hw)+1)]
    if which=='bl': return [(x,ty-hh+(cx-x)/2) for x in range(int(cx-hw),int(cx)+1)]
    if which=='br': return [(x,ty-hh+(x-cx)/2) for x in range(int(cx),int(cx+hw)+1)]
def merlons(L,cx,gy,hw,H,lit='#CFC6B4',sh='#9A9284',topc='#E4DCCB',h=3,step=3,which=('bl','br','fl','fr')):
    for w in which:
        for (x,y) in edge_points(cx,gy,hw,H,w):
            k=int(abs(x-cx))//step
            if k%2==0:
                left = x<=cx
                for d in range(1,h+1): L.put(x,round(y)-d,hx(lit if left else sh))
                L.put(x,round(y)-h-1,hx(topc))
def tri(L,p1,p2,p3,fn):
    xs=[p1[0],p2[0],p3[0]]; ys=[p1[1],p2[1],p3[1]]
    def s(a,b,c): return (a[0]-c[0])*(b[1]-c[1])-(b[0]-c[0])*(a[1]-c[1])
    for y in range(int(min(ys)),int(max(ys))+1):
        for x in range(int(min(xs)),int(max(xs))+1):
            p=(x+.5,y+.5); d1=s(p,p1,p2); d2=s(p,p2,p3); d3=s(p,p3,p1)
            if not((d1<0 or d2<0 or d3<0) and (d1>0 or d2>0 or d3>0)): L.put(x,y,fn(x,y))
def pyramid(L,cx,ty,hw,rise,lit,dk,lit2,dk2,ridge=None,stripe=3):
    hh=hw/2; left=(cx-hw,ty); right=(cx+hw,ty); bot=(cx,ty+hh); back=(cx,ty-hh); ap=(cx,ty-rise)
    A,Ad,B,Bd=hx(lit),hx(dk),hx(lit2),hx(dk2)
    tri(L,back,left,ap,lambda x,y:A if y%stripe else Ad)
    tri(L,back,right,ap,lambda x,y:B if y%stripe else Bd)
    tri(L,left,bot,ap,lambda x,y:A if (y+x//4)%stripe else Ad)
    tri(L,bot,right,ap,lambda x,y:B if (y+x//4)%stripe else Bd)
    if ridge:
        for y in range(int(ap[1]),int(bot[1])+1): L.put(cx,y,hx(ridge))
    return ap
def flag(L,x,y,h=9,col='#4C7FE0',mark='#F2C14E'):
    for yy in range(y-h,y+1): L.put(x,yy,hx('#4A3020'))
    for i,row in enumerate(['XXXXXX','XXGGXX','XXXXX ','XXXX  ']):
        for j,ch in enumerate(row):
            if ch=='X': L.put(x+1+j,y-h+i,hx(col))
            if ch=='G': L.put(x+1+j,y-h+i,hx(mark))
def face_y(cx,gy,hw,x):  # ground y of front edge at x
    return gy+hw/2-abs(x-cx)/2
def door(L,cx,gy,hw,x0,w,h,side='L',col='#6B4226',col2='#5A361E',arch=True):
    for i,x in enumerate(range(x0,x0+w)):
        yb=face_y(cx,gy,hw,x)
        for y in range(int(round(yb-h)),int(round(yb))):
            if arch and y<yb-h+1 and i in (0,w-1): continue
            L.put(x,y,hx(col if i%2==0 else col2))
def slit(L,x,yb,h=6):
    for y in range(int(yb-h),int(yb)): L.put(x,y,hx('#241814'))
def window(L,x,yb,w=3,h=4,glow=False):
    for i in range(w):
        for y in range(int(yb-h),int(yb)):
            L.put(x+i,y,hx('#F2C14E') if glow else hx('#2A1E18'))
# ---------- rectangular boxes in tile units
def corners(cx,gy,a,b,T=16):
    P=lambda c,r:(cx+(c-r)*T, gy+(c+r)*T/2)
    return {'top':P(-a,-b),'right':P(a,-b),'bot':P(a,b),'left':P(-a,b)}
def _seg(p,q):
    pts=[]; n=int(abs(q[0]-p[0]))
    for i in range(n+1):
        t=i/n if n else 0; pts.append((p[0]+(q[0]-p[0])*t, p[1]+(q[1]-p[1])*t, i))
    return pts
def rbox(L,cx,gy,a,b,H,mat,top=None,shade_ground=True):
    C=corners(cx,gy,a,b)
    for (p,q,left) in ((C['left'],C['bot'],True),(C['bot'],C['right'],False)):
        for (x,yb,u) in _seg(p,q):
            for y in range(int(round(yb-H)),int(round(yb))+1):
                v=yb-y; c=mat(u,v,left)
                if shade_ground and v<2.5: c=mul(c,0.82)
                L.put(x,y,c)
    if top:
        up=lambda p:(p[0],p[1]-H)
        tri(L,up(C['top']),up(C['right']),up(C['bot']),lambda x,y:hx(top))
        tri(L,up(C['top']),up(C['bot']),up(C['left']),lambda x,y:hx(top))
    return C
def rmerlons(L,cx,gy,a,b,H,lit='#CFC6B4',sh='#9A9284',topc='#E4DCCB',h=3,step=3,back=True):
    C=corners(cx,gy,a,b)
    edges=[]
    if back: edges+= [(C['top'],C['left'],True),(C['top'],C['right'],False)]
    edges+= [(C['left'],C['bot'],True),(C['bot'],C['right'],False)]
    for (p,q,left) in edges:
        for (x,y,i) in _seg(p,q):
            if (i//step)%2==0:
                yy=round(y-H)
                for d in range(1,h+1): L.put(x,yy-d,hx(lit if left else sh))
                L.put(x,yy-h-1,hx(topc))
