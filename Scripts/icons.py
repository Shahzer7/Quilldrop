from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.geometry import LineString,Point
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
def l(*xy,w=2):
 return LineString(list(zip(xy[::2],xy[1::2]))).buffer(w/2,resolution=5)
def d(x,y,r=1.6): return Point(x,y).buffer(r,resolution=8)
def rect(a,b,c,e):return l(a,b,c,b,c,e,a,e,a,b)
icons=[
[l(2,19,2,5,9,5,11,7,21,7,21,9),l(2,19,5,10,23,10,20,19,2,19)],
[l(3,14,3,20,21,20,21,14),l(12,3,12,15),l(7,10,12,15,17,10)],
[l(2,19,8,4,14,19),l(5,13,11,13),l(15,19,19,10,23,19),l(17,16,21,16)],
[l(6,4,6,20,14,20,17,19,19,16,18,13,15,12,6,12,w=3),l(6,4,14,4,17,5,18,8,17,11,14,12,w=3)],
[l(10,4,20,4,w=2.4),l(4,20,14,20,w=2.4),l(15,4,9,20,w=3)],
[l(5,4,5,11,6,14,9,16,15,16,18,14,19,11,19,4,w=2.4),l(4,20,20,20)],
[d(4,y) for y in [5,12,19]]+[l(9,y,21,y) for y in [5,12,19]],
[d(x,12,2) for x in [5,12,19]],
[l(3,10,3,4,9,4),l(15,4,21,4,21,10),l(3,14,3,20,9,20),l(15,20,21,20,21,14),d(12,12,2)],
[l(5,2,14,2,20,8,20,21,5,21,5,2),l(14,2,14,8,20,8),l(9,12,16,12),l(9,16,14,16)],
[l(4,10,4,21,20,21,20,10),l(12,3,12,15),l(7,8,12,3,17,8)],
[l(4,12,20,12,w=2.6),l(12,4,12,20,w=2.6)],
[rect(2,5,22,19),l(2,6,12,14,22,6)],
[d(8,8,3.6),d(17,9,3),l(2,19,3,16,6,14,10,14,13,16,14,19),l(16,15,19,15,21,16,22,19)],
[rect(4,4,20,21),l(9,2,15,2,15,6,9,6,9,2),l(8,13,11,16,16,10)],
[rect(2,4,22,20),l(2,18,8,12,12,16,16,11,22,17),d(8,9)],
[rect(2,4,22,20),l(2,10,22,10),l(9,4,9,20),l(16,4,16,20)],
[d(10,10,7).difference(d(10,10,5)),l(15,15,21,21,w=2.6)],
[l(4,5,20,5),l(4,10,16,10),l(4,15,20,15),l(4,20,12,20)],
[l(4,5,20,5),l(7,10,17,10),l(4,15,20,15),l(8,20,16,20)]
]
fb=FontBuilder(1000,isTTF=True)
names=['.notdef']+['qd%d'%i for i in range(len(icons))]
fb.setupGlyphOrder(names)
fb.setupCharacterMap({0xe000+i:n for i,n in enumerate(names[1:])})
glyphs={'.notdef':TTGlyphPen(None).glyph()}
metrics={'.notdef':(1000,0)}
for n,shapes in zip(names[1:],icons):
 p=TTGlyphPen(None)
 shape=unary_union(shapes)
 for g in getattr(shape,'geoms',[shape]):
  g=orient(g,1)
  for ring in [g.exterior,*g.interiors]:
   for i,(x,y) in enumerate(list(ring.coords)[:-1]):
    (p.moveTo if not i else p.lineTo)((round(x*40+20),round(800-y*40)))
   p.closePath()
 glyphs[n]=p.glyph()
 metrics[n]=(1000,round(shape.bounds[0]*40+20))
fb.setupGlyf(glyphs)
fb.setupHorizontalMetrics(metrics)
fb.setupHorizontalHeader(ascent=840,descent=-200)
fb.setupNameTable(dict(familyName='Quilldrop Ink',styleName='Regular',uniqueFontIdentifier='QuilldropInk-Regular',fullName='Quilldrop Ink Regular',psName='QuilldropInk-Regular'))
fb.setupOS2(sTypoAscender=840,sTypoDescender=-200,usWinAscent=840,usWinDescent=200)
fb.setupPost()
fb.save('Quilldrop/QuilldropInk.ttf')
