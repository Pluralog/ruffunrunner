import math, colorsys
HEART=[(-1,-0.38),(-0.78,-0.82),(-0.32,-0.88),(0,-0.52),(0.32,-0.88),(0.78,-0.82),(1,-0.38),(0.86,0.14),(0,1.0),(-0.86,0.14)]
DIAM=[(0,-1),(0.36,-0.5),(0.72,0),(0.36,0.5),(0,1),(-0.36,0.5),(-0.72,0),(-0.36,-0.5)]
SPADE=[(0,-1),(0.5,-0.55),(0.92,-0.1),(0.86,0.3),(0.55,0.48),(0.2,0.36),(0.34,0.96),(-0.34,0.96),(-0.2,0.36),(-0.55,0.48),(-0.86,0.3),(-0.92,-0.1),(-0.5,-0.55)]
CLUB=[(0,-1),(0.3,-0.92),(0.4,-0.62),(0.24,-0.34),(0.56,-0.42),(0.86,-0.28),(0.96,0.04),(0.8,0.32),(0.48,0.38),(0.22,0.24),(0.34,0.96),(-0.34,0.96),(-0.22,0.24),(-0.48,0.38),(-0.8,0.32),(-0.96,0.04),(-0.86,-0.28),(-0.56,-0.42),(-0.24,-0.34),(-0.4,-0.62),(-0.3,-0.92)]
RED=["#F0605A","#E5524C","#E44A45","#CB2C30","#C92D31","#A92327","#8A1A1F","#621015","#9E2226","#D63E3B"]
def pal(h,s,l0,l1,n=10):
    out=[]
    for k in range(n):
        L=l0+(l1-l0)*k/(n-1); S=min(1,s+(0.45-L)*0.3)
        r,g,b=colorsys.hls_to_rgb(h/360,L,S); out.append('#%02x%02x%02x'%(int(r*255),int(g*255),int(b*255)))
    return out
def lum(c): return int(c[1:3],16)*.3+int(c[3:5],16)*.59+int(c[5:7],16)*.11
def suit(shape,hc,palette,edge):
    p=sorted(palette,key=lum,reverse=True); tris=[]
    for i in range(len(shape)):
        a,b=shape[i],shape[(i+1)%len(shape)]
        mx,my=(a[0]+b[0])/2-hc[0],(a[1]+b[1])/2-hc[1]; n=math.hypot(mx,my) or 1
        tris.append(((mx/n)*-0.6+(my/n)*-0.8,(a,b)))
    order=sorted(range(len(tris)),key=lambda i:-tris[i][0])
    col={i:p[min(len(p)-1,int(k*len(p)/len(tris)))] for k,i in enumerate(order)}
    t=lambda q:f"{q[0]*100:.1f},{q[1]*100:.1f}"
    o=[]
    for i,(d,(a,b)) in enumerate(tris):
        c=col[i]; o.append(f'<polygon points="{t(hc)} {t(a)} {t(b)}" fill="{c}" stroke="{c}" stroke-width="1.2" stroke-linejoin="round"/>')
    for d,(a,b) in tris: o.append(f'<polyline points="{t(a)} {t(hc)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.2" stroke-width="2"/>')
    o.append(f'<polygon points="{" ".join(t(q) for q in shape)}" fill="none" stroke="{edge}" stroke-opacity="0.4" stroke-width="2.5" stroke-linejoin="round"/>')
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-104 -104 208 208" width="208" height="208">'+''.join(o)+'</svg>'
S={'herz':(HEART,(-0.12,-0.22),RED,'#FF8A80'),
   'karo':(DIAM,(-0.1,-0.14),pal(24,.92,.66,.22),'#FFC08A'),
   'pik':(SPADE,(-0.1,-0.18),pal(150,.72,.56,.14),'#8FD889'),
   'kreuz':(CLUB,(-0.06,-0.16),pal(30,.06,.58,.07),'#CFC8BE')}
for k,(sh,hc,pp,e) in S.items(): open(f'assets/suit-{k}.svg','w').write(suit(sh,hc,pp,e))
CW,CH=440,620
P=dict(a=(0,0),b=(CW,0),c=(CW,CH),d=(0,CH),m=(190,250),n=(270,400))
F=[("a b m","#FFFFFF"),("b c n m","#F4F0E9"),("c d n","#ECE6DD"),("d a m n","#FAF8F4")]
pt=lambda s:" ".join("%d,%d"%P[k] for k in s.split())
face=('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 440 620" width="440" height="620" preserveAspectRatio="none"><defs><linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.6"/><stop offset="0.4" stop-color="#FFFFFF" stop-opacity="0"/><stop offset="1" stop-color="#C9A25A" stop-opacity="0.12"/></linearGradient></defs>'
 +''.join(f'<polygon points="{pt(s)}" fill="{c}"/>' for s,c in F)
 +''.join(f'<polygon points="{pt(s)}" fill="none" stroke="#B89A6A" stroke-opacity="0.1" stroke-width="3" stroke-linejoin="round"/>' for s,c in F)
 +'<rect width="440" height="620" fill="url(#s)"/></svg>')
open('assets/card-face.svg','w').write(face)

# --- überarbeitete Pik/Kreuz ---
SPADE=[(-1,.30),(-.78,.74),(-.32,.80),(-.1,.56),(-.22,.98),(.22,.98),(.1,.56),(.32,.80),(.78,.74),(1,.30),(.86,-.2),(0,-1),(-.86,-.2)]
def inside(x,y):
    for cx,cy in [(0,-.5),(-.5,.06),(.5,.06)]:
        if (x-cx)**2+(y-cy)**2<=.42**2: return True
    if .2<=y<=.98:
        w=.1+(y-.2)/(.78)*.18
        if abs(x)<=w: return True
    if abs(x)<=.2 and -.5<=y<=.3: return True
    return False
C=(0,-.08); CL=[]
import math
angs=[i*360/18 for i in range(18)]
for a in sorted(angs+[180-14.6,180+14.6]):
    r=math.radians(a); dx,dy=math.sin(r),-math.cos(r); d=0
    while inside(C[0]+dx*(d+.005),C[1]+dy*(d+.005)) and d<1.2: d+=.005
    CL.append((round(C[0]+dx*d,3),round(C[1]+dy*d,3)))
S['pik']=(SPADE,(-0.1,-0.12),pal(150,.7,.46,.1),'#8FD889')
S['kreuz']=(CL,(-0.06,-0.14),pal(30,.06,.5,.06),'#CFC8BE')
for k,(sh,hc,pp,e) in S.items(): open(f'assets/suit-{k}.svg','w').write(suit(sh,hc,pp,e))

# --- zweifarbig: Karo rot (Rubin), Pik schwarz (Onyx) ---
open('assets/suit-karo-rot.svg','w').write(suit(DIAM,(-0.1,-0.14),RED,'#FF8A80'))
open('assets/suit-pik-schwarz.svg','w').write(suit(SPADE,(-0.1,-0.12),pal(30,.06,.5,.06),'#CFC8BE'))
