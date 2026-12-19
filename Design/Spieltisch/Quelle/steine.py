import math, colorsys, random
random.seed(11)
def hsl(h,s,L):
    S=min(1,max(0,s+(0.45-L)*0.3)); L=max(.05,min(.92,L))
    r,g,b=colorsys.hls_to_rgb(h/360,L,S); return '#%02x%02x%02x'%(int(r*255),int(g*255),int(b*255))
C={'citrin':(40,1,.52),'saphir':(224,.88,.46),'aquamarin':(186,.9,.46),'rubin':(350,.88,.48),'amethyst':(276,.72,.52),'smaragd':(145,.88,.38)}
EDGE={'citrin':'#7A4B00','saphir':'#0B1E45','aquamarin':'#063C44','rubin':'#4A0612','amethyst':'#2A0E40','smaragd':'#05331A'}
def P(pts): return ' '.join('%.1f,%.1f'%(x*100,y*100) for x,y in pts)
def face(pts,stone,L,out):
    h,s,b=C[stone]; c=hsl(h,s,b+L)
    out.append(f'<polygon points="{P(pts)}" fill="{c}" stroke="{c}" stroke-width="1.2" stroke-linejoin="round"/>')
    out.append(f'<polygon points="{P(pts)}" fill="none" stroke="#fff" stroke-opacity=".16" stroke-width="1.8" stroke-linejoin="round"/>')
def light(nx,ny): n=math.hypot(nx,ny) or 1; return (-.6*nx-.8*ny)/n
def rot(pts,a,dx=0,dy=0):
    c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); return [(x*c-y*s+dx,x*s+y*c+dy) for x,y in pts]
def outline(pts,stone,out): out.append(f'<polygon points="{P(pts)}" fill="none" stroke="{EDGE[stone]}" stroke-opacity=".55" stroke-width="2.6" stroke-linejoin="round"/>')

def crystal(stone,cx,w,top,shoulder,base,tilt,dy=0,scale=1):
    # Kristallspitze: 3 sichtbare Prismenflächen + 3 Endflächen
    xs=[-w,-w*.3,w*.38,w]; sy=[shoulder+.04,shoulder-.06,shoulder-.03,shoulder+.06]; by=[base,base+.05,base+.02,base-.03]
    tip=(w*.05,top); o=[]
    def T(p): return rot([(p[0]*scale,p[1]*scale)],tilt,cx,dy)[0]
    shades=[.16,.02,-.16]; tsh=[.26,.14,-.04]
    for i in range(3):
        q=[(xs[i],sy[i]),(xs[i+1],sy[i+1]),(xs[i+1],by[i+1]),(xs[i],by[i])]
        face([T(p) for p in q],stone,shades[i],o)
    for i in range(3):
        face([T(p) for p in [(xs[i],sy[i]),(xs[i+1],sy[i+1]),tip]],stone,tsh[i],o)
    out=[(xs[0],sy[0]),tip,(xs[3],sy[3]),(xs[3],by[3]),(xs[2],by[2]),(xs[1],by[1]),(xs[0],by[0])]
    outline([T(p) for p in out],stone,o)
    return o

def rough(stone,n,rx,ry,jit,inner,amp=.22,seed=0,ang=0):
    random.seed(seed); out=[]
    for k in range(n):
        a=2*math.pi*k/n+.2; j=random.uniform(1-jit,1+jit*.4)
        out.append((math.sin(a)*rx*j,-math.cos(a)*ry*j))
    out=rot(out,ang)
    cx,cy=-.08,-.1
    inn=[(cx+(x-cx)*inner+random.uniform(-.05,.05),cy+(y-cy)*inner+random.uniform(-.05,.05)) for x,y in out[::2]]
    o=[]
    # Ring-Streifen
    m=len(inn)
    for k in range(n):
        a,b=out[k],out[(k+1)%n]; i0=(k//2)%m; i1=((k+1)//2)%m
        tri=[a,b,inn[i1]] if i0==i1 else [a,b,inn[i1],inn[i0]]
        mx=sum(p[0] for p in tri)/len(tri); my=sum(p[1] for p in tri)/len(tri)
        face(tri,stone,amp*light(mx-cx,my-cy)+random.uniform(-.04,.04),o)
    for k in range(m):
        a,b=inn[k],inn[(k+1)%m]; mx,my=(a[0]+b[0])/2,(a[1]+b[1])/2
        face([a,b,(cx,cy)],stone,.08+amp*.6*light(mx-cx,my-cy),o)
    outline(out,stone,o); return o

def column(stone):
    # Säulenkristall mit flacher Endfläche, schräg
    w=.44; o=[]
    def T(p): return rot([p],-22,0.02,0.04)[0]
    xs=[-w,-w*.25,w*.35,w]; top=-.95; base=.95
    for i,sh in enumerate([.16,.02,-.16]):
        face([T(p) for p in [(xs[i],top+.12),(xs[i+1],top+.18 if i==0 else top+.16),(xs[i+1],base),(xs[i],base-.04)]],stone,sh,o)
    face([T(p) for p in [(xs[0],top+.12),(xs[1]-.02,top),(xs[3]-.04,top-.02),(xs[3],top+.1),(xs[2],top+.16),(xs[1],top+.18)]],stone,.3,o)
    outline([T(p) for p in [(xs[0],top+.12),(xs[1]-.02,top),(xs[3]-.04,top-.02),(xs[3],top+.1),(xs[3],base),(xs[0],base-.04)]],stone,o)
    return o

def plate(stone):
    # Rubin: flacher sechseckiger Tafelkristall, schräg von oben
    top=[(math.cos(math.radians(60*k+10))*.88, math.sin(math.radians(60*k+10))*.5-.12) for k in range(6)]
    d=.34; o=[]
    for k in range(6):
        a,b=top[k],top[(k+1)%6]
        if (a[1]+b[1])/2>-.12:
            face([a,b,(b[0],b[1]+d),(a[0],a[1]+d)],stone,-.06+(-.14 if a[0]+b[0]>0 else .04),o)
    cx,cy=-.06,-.16
    for k in range(6):
        a,b=top[k],top[(k+1)%6]; face([a,b,(cx,cy)],stone,.1+.16*light((a[0]+b[0])/2-cx,(a[1]+b[1])/2-cy),o)
    o.append(f'<polygon points="{P([(cx+(x-cx)*.45,cy+(y-cy)*.45) for x,y in top])}" fill="#fff" fill-opacity=".14"/>')
    full=[]
    for p in top:
        full.append(p)
    outline([top[5],top[0],(top[0][0],top[0][1]+d),(top[1][0],top[1][1]+d),(top[2][0],top[2][1]+d),(top[3][0],top[3][1]+d),top[3],top[4]],stone,o)
    return o

def cluster(stone):
    o=[]
    o+=crystal(stone,-.42,.26,-.7,-.2,.82,-24,.1,.85)
    o+=crystal(stone,.44,.24,-.62,-.18,.84,22,.12,.8)
    o+=crystal(stone,0,.34,-1.02,-.36,.9,-3,0,1)
    return o

SH={'citrin':lambda:crystal('citrin',0,.46,-1.02,-.34,.92,-10),
    'saphir':lambda:rough('saphir',12,.95,.78,.1,.52,.24,3,-8),
    'aquamarin':lambda:column('aquamarin'),
    'rubin':lambda:plate('rubin'),
    'amethyst':lambda:cluster('amethyst'),
    'smaragd':lambda:rough('smaragd',10,.92,.84,.16,.5,.26,5,14)}
for k,f in SH.items():
    open(f'assets/stone-{k}.svg','w').write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-110 -110 220 220" width="220" height="220">'+''.join(f())+'</svg>')
