from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
def text_path(txt, font="/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf", size=100, tracking=-0.04):
    f=TTFont(font); gs=f.getGlyphSet(); cmap=f.getBestCmap(); upm=f["head"].unitsPerEm; s=size/upm
    x=0; d=""
    for ch in txt:
        g=cmap[ord(ch)]; pen=SVGPathPen(gs)
        gs[g].draw(TransformPen(pen,(s,0,0,-s,x,0)))
        d+=pen.getCommands()+" "; x+=gs[g].width*s+tracking*size
    capH=f["OS/2"].sCapHeight*s
    return d, x-tracking*size, capH
if __name__=="__main__":
    d,w,h=text_path("10"); print(w,h,d[:80])
