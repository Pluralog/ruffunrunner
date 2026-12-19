import math, os, sys
RANK='A'
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
def text_path(txt, font=os.environ.get("INTER_FONT","/usr/share/fonts/opentype/inter/InterDisplay-ExtraBold.otf"), size=100, tracking=-0.04):
    f=TTFont(font); gs=f.getGlyphSet(); cmap=f.getBestCmap(); upm=f["head"].unitsPerEm; s=size/upm
    x=0; d=""
    for ch in txt:
        g=cmap[ord(ch)]; pen=SVGPathPen(gs)
        gs[g].draw(TransformPen(pen,(s,0,0,-s,x,0)))
        d+=pen.getCommands()+" "; x+=gs[g].width*s+tracking*size
    return d, x-tracking*size, f["OS/2"].sCapHeight*s
HEART=[(-1,-0.38),(-0.78,-0.82),(-0.32,-0.88),(0,-0.52),(0.32,-0.88),(0.78,-0.82),(1,-0.38),(0.86,0.14),(0,1.0),(-0.86,0.14)]
HC=(-0.12,-0.22)
RED=["#F0605A","#E5524C","#E44A45","#CB2C30","#C92D31","#A92327","#8A1A1F","#621015","#9E2226","#D63E3B"]
def lum(c): return int(c[1:3],16)*.3+int(c[3:5],16)*.59+int(c[5:7],16)*.11
def heart(cx,cy,s,lw=2):
    pal=sorted(RED,key=lum,reverse=True); tris=[]
    for i in range(len(HEART)):
        a,b=HEART[i],HEART[(i+1)%len(HEART)]
        mx,my=(a[0]+b[0])/2-HC[0],(a[1]+b[1])/2-HC[1]; n=math.hypot(mx,my)
        tris.append(((mx/n)*-0.6+(my/n)*-0.8,(a,b)))
    order=sorted(range(len(tris)),key=lambda i:-tris[i][0])
    col={i:pal[min(len(pal)-1,int(k*len(pal)/len(tris)))] for k,i in enumerate(order)}
    t=lambda p:f"{p[0]*s:.1f},{p[1]*s:.1f}"; o=[]
    for i,(d,(a,b)) in enumerate(tris):
        c=col[i]; o.append(f'<polygon points="{t(HC)} {t(a)} {t(b)}" fill="{c}" stroke="{c}" stroke-width="1.2" stroke-linejoin="round"/>')
    for d,(a,b) in tris: o.append(f'<polyline points="{t(a)} {t(HC)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.2" stroke-width="{lw}"/>')
    o.append(f'<polygon points="{" ".join(t(p) for p in HEART)}" fill="none" stroke="#FF8A80" stroke-opacity="0.4" stroke-width="{lw*1.2}" stroke-linejoin="round"/>')
    return f'<g transform="translate({cx},{cy})">'+"".join(o)+'</g>'
CW,CH,R=440,625,44
def face(corner=False):
    P=dict(a=(0,0),b=(CW,0),c=(CW,CH),d=(0,CH),m=(190,252),n=(270,404))
    F=[("a b m","#FFFFFF"),("b c n m","#F4F0E9"),("c d n","#ECE6DD"),("d a m n","#FAF8F4")]
    pt=lambda s:" ".join("%d,%d"%P[k] for k in s.split())
    b=(f'<clipPath id="cc"><rect width="{CW}" height="{CH}" rx="{R}"/></clipPath><g clip-path="url(#cc)">'
       +"".join(f'<polygon points="{pt(s)}" fill="{c}"/>' for s,c in F)
       +"".join(f'<polygon points="{pt(s)}" fill="none" stroke="#B89A6A" stroke-opacity="0.08" stroke-width="2"/>' for s,c in F)
       +f'<rect width="{CW}" height="{CH}" fill="url(#sheen)"/>')
    if corner:
        k=150
        b+=(f'<polygon points="{CW-k},0 {CW},0 {CW},{k}" fill="#FDBE21"/>'
            f'<polygon points="{CW-k},0 {CW-k*.45},0 {CW},{k*.45} {CW},{k}" fill="#FFE7A0" fill-opacity=".55"/>'
            f'<polygon points="{CW-k*.3},0 {CW},0 {CW},{k*.3}" fill="#D89A0C" fill-opacity=".0"/>'
            f'<polyline points="{CW-k},0 {CW},{k}" fill="none" stroke="#D89A0C" stroke-width="3"/>')
    b+='</g>'
    b+=(f'<rect x="1.5" y="1.5" width="{CW-3}" height="{CH-3}" rx="{R-1.5}" fill="none" stroke="#FFFFFF" stroke-width="3"/>'
        f'<rect width="{CW}" height="{CH}" rx="{R}" fill="none" stroke="#C9A25A" stroke-opacity="0.4" stroke-width="2"/>')
    d,w,h=text_path(RANK,size=150)
    b+=f'<path d="{d}" transform="translate(40,{40+h})" fill="#B8202A"/>'
    b+=heart(40+52,40+h+30+48,50,1.6)
    b+=heart(CW-38-120,CH-46-120,120,2.4)
    return b
DEFS='''<linearGradient id="sheen" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.6"/><stop offset="0.4" stop-color="#FFFFFF" stop-opacity="0"/><stop offset="1" stop-color="#C9A25A" stop-opacity="0.12"/></linearGradient>
<linearGradient id="bgY" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFCB45"/><stop offset="0.55" stop-color="#FDBE21"/><stop offset="1" stop-color="#F2A60F"/></linearGradient>
<radialGradient id="glowY" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FFF4C8" stop-opacity="0.75"/><stop offset="1" stop-color="#FFF4C8" stop-opacity="0"/></radialGradient>
<linearGradient id="bgD" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2B1D1F"/><stop offset="1" stop-color="#0B0708"/></linearGradient>
<radialGradient id="key" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FDD678" stop-opacity="0.32"/><stop offset="1" stop-color="#FDD678" stop-opacity="0"/></radialGradient>
<radialGradient id="rim" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#CB2C30" stop-opacity="0.45"/><stop offset="1" stop-color="#CB2C30" stop-opacity="0"/></radialGradient>
<radialGradient id="cs" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="SHADOW" stop-opacity="SOP"/><stop offset="0.6" stop-color="SHADOW" stop-opacity="SOP2"/><stop offset="1" stop-color="SHADOW" stop-opacity="0"/></radialGradient>'''
PLACE=f'translate(512,512) scale(1.2) translate({-CW/2+5},{-CH/2+6}) rotate(-8 {CW/2} {CH/2})'
def shadow():
    # Schatten als weiche Ellipse unter der Karte, nach unten rechts versetzt (keine Filter)
    return f'<g transform="translate(512,512) scale(1.2) translate({-CW/2+5},{-CH/2+6}) rotate(-8 {CW/2} {CH/2})"><ellipse cx="{CW/2+46}" cy="{CH/2+60}" rx="{CW*0.78}" ry="{CH*0.66}" fill="url(#cs)"/></g>'
def icon(bg,corner=False,shadowCol='#7A4A00',sop=.5):
    defs=DEFS.replace('SHADOW',shadowCol).replace('SOP2',str(sop*.55)).replace('SOP',str(sop))
    if bg=='yellow':
        back='<rect width="1024" height="1024" fill="url(#bgY)"/><ellipse cx="512" cy="500" rx="470" ry="470" fill="url(#glowY)"/>'
    else:
        back=('<rect width="1024" height="1024" fill="url(#bgD)"/>'
              '<ellipse cx="200" cy="120" rx="620" ry="560" fill="url(#key)"/>'
              '<ellipse cx="900" cy="960" rx="520" ry="440" fill="url(#rim)"/>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{defs}</defs>'
            +back+shadow()+f'<g transform="{PLACE}"><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/>{face(corner)}</g></svg>')
def layer_bg(dark=False):
    defs=DEFS.replace('SHADOW','#7A4A00').replace('SOP2','0').replace('SOP','0')
    back=('<rect width="1024" height="1024" fill="url(#bgK)"/><ellipse cx="512" cy="512" rx="470" ry="470" fill="url(#glowK)"/>' if dark
          else '<rect width="1024" height="1024" fill="url(#bgY)"/><ellipse cx="512" cy="500" rx="470" ry="470" fill="url(#glowY)"/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{defs}{DARKDEFS}</defs>{back}</svg>'
DARKDEFS='''<linearGradient id="bgK" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2A2620"/><stop offset="1" stop-color="#0E0D0B"/></linearGradient>
<radialGradient id="glowK" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FDBE21" stop-opacity="0.28"/><stop offset="1" stop-color="#FDBE21" stop-opacity="0"/></radialGradient>'''
def full(dark=False):
    defs=DEFS.replace('SHADOW','#000000' if dark else '#7A4A00').replace('SOP2',str(.5*.55 if dark else .5*.55)).replace('SOP','0.5')
    bg=layer_bg(dark).split('</defs>')[1].replace('</svg>','')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{defs}{DARKDEFS}</defs>'
            +bg+shadow()+f'<g transform="{PLACE}"><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/>{face()}</g></svg>')
def card_layer():
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{DEFS.replace("SHADOW","#000").replace("SOP2","0").replace("SOP","0")}</defs>'
            +f'<g transform="{PLACE}"><rect width="{CW}" height="{CH}" rx="{R}" fill="#FFFFFF"/>{face()}</g></svg>')
if __name__=="__main__":
    out=sys.argv[1] if len(sys.argv)>1 else "herzass_ios"
    os.makedirs(out,exist_ok=True)
    open(f"{out}/AppIcon.svg","w").write(full())
    open(f"{out}/AppIcon-dark.svg","w").write(full(True))
    open(f"{out}/layer-background.svg","w").write(layer_bg())
    open(f"{out}/layer-card.svg","w").write(card_layer())
