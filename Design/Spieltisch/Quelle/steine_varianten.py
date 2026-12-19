import math, random
import steine as R
from steine import face, outline, rot, light, P, C, EDGE, hsl
C.update({'amber':(32,1,.48),'tuerkis':(176,.72,.48),'amazonit':(170,.55,.5),'aqua2':(190,.9,.48)})
EDGE.update({'amber':'#5A2E00','tuerkis':'#0A3A38','amazonit':'#0B3A34','aqua2':'#063C44'})
def dterm(stone,tilt=-32):
    w=.54; xs=[-w,-w*.28,w*.36,w]; sh=-.34; bs=.34; tip=(0.02,-.98); bot=(-0.02,.98); o=[]
    T=lambda p: rot([p],tilt)[0]
    for i,s in enumerate([.16,.02,-.16]):
        face([T(p) for p in [(xs[i],sh),(xs[i+1],sh-.04),(xs[i+1],bs+.03),(xs[i],bs)]],stone,s,o)
    for i,s in enumerate([.28,.14,-.04]):
        face([T(p) for p in [(xs[i],sh),(xs[i+1],sh-.04),tip]],stone,s,o)
    for i,s in enumerate([-.02,-.14,-.26]):
        face([T(p) for p in [(xs[i],bs),(xs[i+1],bs+.03),bot]],stone,s,o)
    outline([T(p) for p in [(xs[0],sh),tip,(xs[3],sh-.04),(xs[3],bs+.03),bot,(xs[0],bs)]],stone,o); return o
def drop(stone):
    pts=[]
    for k in range(16):
        a=2*math.pi*k/16; x=math.sin(a); y=-math.cos(a)
        if y<0: x*=(1+y*0.5)
        pts.append((x*.78+math.sin(a*3)*.03,y*.95))
    pts=rot(pts,18); o=[]; cx,cy=-.06,.06
    inn=[(cx+(x-cx)*.55,cy+(y-cy)*.55) for x,y in pts]
    for k in range(16):
        a,b=pts[k],pts[(k+1)%16]; mx,my=(a[0]+b[0])/2-cx,(a[1]+b[1])/2-cy
        q=[a,b,inn[(k+1)%16],inn[k]]; h,s,bb=C[stone]; c=hsl(h,s,bb+.12*light(mx,my))
        o.append(f'<polygon points="{P(q)}" fill="{c}" stroke="{c}" stroke-width="1.5"/>')
    h,s,bb=C[stone]; o.append(f'<polygon points="{P(inn)}" fill="{hsl(h,s,bb+.08)}" stroke="{hsl(h,s,bb+.08)}" stroke-width="1.5"/>')
    o.append('<ellipse cx="-30" cy="-32" rx="16" ry="26" transform="rotate(28 -30 -32)" fill="#fff" fill-opacity=".38"/>')
    o.append('<ellipse cx="-12" cy="-58" rx="6" ry="9" fill="#fff" fill-opacity=".5"/>')
    outline(pts,stone,o); return o
def nugget(stone):
    o=R.rough(stone,12,.94,.8,.08,.55,.16,8,-6)
    o.append('<polyline points="-70,-20 -40,-8 -22,10 6,14 30,36 54,40" fill="none" stroke="#1E3A3A" stroke-opacity=".55" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>')
    o.append('<polyline points="-10,-60 -4,-34 -22,10" fill="none" stroke="#1E3A3A" stroke-opacity=".45" stroke-width="3" stroke-linecap="round"/>')
    o.append('<polyline points="30,36 26,62" fill="none" stroke="#1E3A3A" stroke-opacity=".45" stroke-width="3" stroke-linecap="round"/>')
    return o
def rhombo(stone):
    # schiefer Block (Rhomboeder), drei sichtbare Flächen
    A=(-.78,-.30);B=(.18,-.62);Cc=(.86,-.34);D=(-.10,-.02)
    dn=(.06,.9)
    add=lambda p:(p[0]+dn[0],p[1]+dn[1])
    o=[]
    face([A,B,Cc,D],stone,.24,o)
    face([A,D,add(D),add(A)],stone,.04,o)
    face([D,Cc,add(Cc),add(D)],stone,-.16,o)
    o.append(f'<polyline points="{P([(-.5,-.2),(.4,-.42)])}" fill="none" stroke="#fff" stroke-opacity=".25" stroke-width="2"/>')
    outline([A,B,Cc,add(Cc),add(D),add(A)],stone,o); return o
def stub(stone):
    w=.62; xs=[-w,-w*.25,w*.35,w]; o=[]
    T=lambda p: rot([p],-12,0,.0)[0]
    tops=[-.34,-.44,-.30,-.40]; b0=[.50,.56,.54,.48]; bx=[-w*.74,-w*.2,w*.28,w*.72]; by=[.74,.84,.82,.72]
    for i,s_ in enumerate([.16,.02,-.16]):
        face([T(p) for p in [(xs[i],tops[i]),(xs[i+1],tops[i+1]),(xs[i+1],b0[i+1]),(xs[i],b0[i])]],stone,s_,o)
    for i,s_ in enumerate([.02,-.12,-.26]):
        face([T(p) for p in [(xs[i],b0[i]),(xs[i+1],b0[i+1]),(bx[i+1],by[i+1]),(bx[i],by[i])]],stone,s_,o)
    top=[(xs[0],tops[0]),(xs[0]+.2,-.74),(xs[2]+.06,-.8),(xs[3],-.6),(xs[3],tops[3]),(xs[2],tops[2]),(xs[1],tops[1])]
    face([T(p) for p in top],stone,.3,o)
    face([T(p) for p in [(xs[0]+.2,-.74),(xs[2]+.06,-.8),(xs[1]+.1,-.52)]],stone,.38,o)
    outline([T(p) for p in [(xs[0],tops[0]),(xs[0]+.2,-.74),(xs[2]+.06,-.8),(xs[3],-.6),(xs[3],b0[3]),(bx[3],by[3]),(bx[2],by[2]),(bx[1],by[1]),(bx[0],by[0]),(xs[0],b0[0])]],stone,o); return o
ALT={'citrin-doppel':lambda:dterm('citrin'),
     'citrin-brocken':lambda:R.rough('citrin',10,.9,.74,.14,.48,.26,31,-18),
     'bernstein':lambda:drop('amber'),
     'tuerkis':lambda:nugget('tuerkis'),
     'amazonit':lambda:rhombo('amazonit'),
     'aqua-stumpf':lambda:stub('aqua2')}
for k,f in ALT.items():
    open(f'assets/alt-{k}.svg','w').write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-110 -110 220 220" width="220" height="220">'+''.join(f())+'</svg>')
