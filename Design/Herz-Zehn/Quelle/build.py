import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glyph import text_path

def squircle(cx=512,cy=512,a=412,n=5.0,steps=360):
    p=[]
    for i in range(steps):
        t=2*math.pi*i/steps; c,s=math.cos(t),math.sin(t)
        p.append(f"{cx+a*math.copysign(abs(c)**(2/n),c):.2f},{cy+a*math.copysign(abs(s)**(2/n),s):.2f}")
    return "M"+" L".join(p)+" Z"
SQ=squircle()

# ---- facettiertes Herz (Einheitskoordinaten, Breite 2) ----
HEART=[(-1,-0.38),(-0.78,-0.82),(-0.32,-0.88),(0,-0.52),(0.32,-0.88),(0.78,-0.82),(1,-0.38),(0.86,0.14),(0,1.0),(-0.86,0.14)]
HC=(-0.12,-0.22)                       # Facettenmitte, leicht nach oben links versetzt
RED=["#F0605A","#E5524C","#E44A45","#CB2C30","#C92D31","#A92327","#8A1A1F","#621015","#9E2226","#D63E3B"]
def lum(c): return int(c[1:3],16)*.3+int(c[3:5],16)*.59+int(c[5:7],16)*.11
def heart(cx,cy,s,rot=0,lines=True,lw=1.2):
    # Facetten fächerförmig, Helligkeit nach Ausrichtung zum Licht oben links
    pal=sorted(RED,key=lum,reverse=True)
    tris=[]
    for i in range(len(HEART)):
        a,b=HEART[i],HEART[(i+1)%len(HEART)]
        mx,my=(a[0]+b[0])/2-HC[0],(a[1]+b[1])/2-HC[1]; n=math.hypot(mx,my)
        d=(mx/n)*-0.6+(my/n)*-0.8
        tris.append((d,(a,b)))
    order=sorted(range(len(tris)),key=lambda i:-tris[i][0])
    col={i:pal[min(len(pal)-1,int(k*len(pal)/len(tris)))] for k,i in enumerate(order)}
    out=[]
    t=lambda p:f"{p[0]*s:.1f},{p[1]*s:.1f}"
    for i,(d,(a,b)) in enumerate(tris):
        c=col[i]; out.append(f'<polygon points="{t(HC)} {t(a)} {t(b)}" fill="{c}" stroke="{c}" stroke-width="1" stroke-linejoin="round"/>')
    if lines:
        for d,(a,b) in tris: out.append(f'<polyline points="{t(a)} {t(HC)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.18" stroke-width="{lw}"/>')
    out.append(f'<polygon points="{" ".join(t(p) for p in HEART)}" fill="none" stroke="#FF8A80" stroke-opacity="0.35" stroke-width="{lw}" stroke-linejoin="round"/>')
    return f'<g transform="translate({cx},{cy}) rotate({rot})">'+"".join(out)+'</g>'

# ---- Karte ----
CW,CH,R=440,620,44
def card_face(small=False):
    # große, ruhige Facetten in Weiß- und Elfenbeintönen, Licht oben links
    P=dict(a=(0,0),b=(CW,0),c=(CW,CH),d=(0,CH),m=(190,250),n=(270,400))
    F=[("a b m","#FFFFFF"),("b c n m","#F4F0E9"),("c d n","#ECE6DD"),("d a m n","#FAF8F4")]
    pt=lambda s:" ".join("%d,%d"%P[k] for k in s.split())
    polys="".join(f'<polygon points="{pt(s)}" fill="{c}"/>' for s,c in F)
    lines="".join(f'<polygon points="{pt(s)}" fill="none" stroke="#B89A6A" stroke-opacity="0.08" stroke-width="2" stroke-linejoin="round"/>' for s,c in F)
    body=(f'<clipPath id="cc"><rect width="{CW}" height="{CH}" rx="{R}"/></clipPath>'
          f'<g clip-path="url(#cc)">{polys}{lines}<rect width="{CW}" height="{CH}" fill="url(#cardsheen)"/></g>'
          f'<rect x="1.5" y="1.5" width="{CW-3}" height="{CH-3}" rx="{R-1.5}" fill="none" stroke="#FFFFFF" stroke-width="3"/>'
          f'<rect width="{CW}" height="{CH}" rx="{R}" fill="none" stroke="#C9A25A" stroke-opacity="0.35" stroke-width="2"/>')
    if small:
        body+=heart(CW/2,CH/2+10,150,lw=3)
        return body
    # Eckzeichen „10“ + Herz, oben links und gedreht unten rechts
    d,w,h=text_path("10",size=76)
    idx=(f'<g transform="translate(30,30)"><path d="{d}" transform="translate(0,{h})" fill="#B8202A"/>'
         '</g>')
    body+=idx+f'<g transform="rotate(180 {CW/2} {CH/2})">{idx}</g>'
    # zehn Herzen im klassischen Bild
    cols=(136,304); rows=(172,268,364,460)
    pips=[(x,y) for x in cols for y in rows]+[(220,220),(220,412)]
    for x,y in pips:
        body+=heart(x,y,38,rot=180 if y>CH/2 else 0,lw=1.2)
    return body

DEFS='''<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFCB45"/><stop offset="0.55" stop-color="#FDBE21"/><stop offset="1" stop-color="#F2A60F"/></linearGradient>
<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FFF4C8" stop-opacity="0.75"/><stop offset="1" stop-color="#FFF4C8" stop-opacity="0"/></radialGradient>
<linearGradient id="cardsheen" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.6"/><stop offset="0.4" stop-color="#FFFFFF" stop-opacity="0"/><stop offset="1" stop-color="#C9A25A" stop-opacity="0.12"/></linearGradient>
<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.45"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0.05"/></linearGradient>
<filter id="shadow" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="24" stdDeviation="24" flood-color="#7A4A00" flood-opacity="0.38"/></filter>'''
def wrap(b): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{DEFS}</defs>{b}</svg>'
PLACE=f'translate({512-CW/2+6},{512-CH/2+8}) rotate(-8 {CW/2} {CH/2})'
def card(small=False,shadow=True):
    f=' filter="url(#shadow)"' if shadow else ''
    return f'<g transform="{PLACE}"><g{f}><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/></g>{card_face(small)}</g>'
def full(small=False):
    return wrap(f'<path d="{SQ}" fill="url(#bg)"/><clipPath id="sq"><path d="{SQ}"/></clipPath>'
                f'<g clip-path="url(#sq)"><ellipse cx="512" cy="500" rx="380" ry="380" fill="url(#glow)"/></g>'
                f'<path d="{SQ}" fill="none" stroke="url(#rim)" stroke-width="4"/>{card(small)}')
IOS_PLACE=f'translate(512,512) scale(1.2) translate({-CW/2+5},{-CH/2+6}) rotate(-8 {CW/2} {CH/2})'
DARKBG='<linearGradient id="bgd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2A2620"/><stop offset="1" stop-color="#0E0D0B"/></linearGradient><radialGradient id="glowd" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FDBE21" stop-opacity="0.28"/><stop offset="1" stop-color="#FDBE21" stop-opacity="0"/></radialGradient>'
def ios(dark=False, card_only=False):
    c=f'<g transform="{IOS_PLACE}"><g filter="url(#shadow)"><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/></g>{card_face()}</g>'
    if card_only: return wrap(f'<g transform="{IOS_PLACE}"><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/>{card_face()}</g>')
    bg=('<rect width="1024" height="1024" fill="url(#bgd)"/><ellipse cx="512" cy="512" rx="470" ry="470" fill="url(#glowd)"/>' if dark
        else '<rect width="1024" height="1024" fill="url(#bg)"/><ellipse cx="512" cy="500" rx="470" ry="470" fill="url(#glow)"/>')
    return wrap(DARKBG+bg+c) if dark else wrap(bg+c)
os.makedirs("herz10_ios",exist_ok=True)
open("herz10_ios/AppIcon.svg","w").write(ios())
open("herz10_ios/AppIcon-dark.svg","w").write(ios(True))
open("herz10_ios/layer-card.svg","w").write(ios(card_only=True))
open("herz10_ios/layer-background.svg","w").write(wrap('<rect width="1024" height="1024" fill="url(#bg)"/><ellipse cx="512" cy="500" rx="470" ry="470" fill="url(#glow)"/>'))
os.makedirs("herz10",exist_ok=True)
open("herz10/AppIcon.svg","w").write(full())
open("herz10/AppIcon-small.svg","w").write(full(True))
open("herz10/layer-background.svg","w").write(wrap('<rect width="1024" height="1024" fill="url(#bg)"/><ellipse cx="512" cy="500" rx="460" ry="460" fill="url(#glow)"/>'))
open("herz10/layer-card.svg","w").write(wrap(card(shadow=False)))
