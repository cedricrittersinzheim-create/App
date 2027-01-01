from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,math
root=Path(__file__).parent
data=json.loads((root/'M6-ai-map.json').read_text())
im=Image.new('RGB',(1400,1020),'#17251e');d=ImageDraw.Draw(im)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(n,b=False):return ImageFont.truetype(bold if b else font,n)
d.text((45,25),'M6 · Eine Welt, zwei Wirtschaften',font=F(39,1),fill='#f0e2bc')
d.text((45,81),'Tatsächlicher autonomer Testzustand: 20 KI-Gebäude, eigene Produktion und Straßen',font=F(23),fill='#c7d4be')
cells=data['cells']
coords=[(x['p'][0]+x['p'][1]*.5,x['p'][1]*math.sqrt(3)/2) for x in cells if x['side']!=0]
minx,maxx=min(x for x,y in coords)-4,max(x for x,y in coords)+4
miny,maxy=min(y for x,y in coords)-4,max(y for x,y in coords)+4
scale=min(1240/(maxx-minx),790/(maxy-miny));x0=(1400-(maxx-minx)*scale)/2;y0=145
def xy(p):return (x0+(p[0]+p[1]*.5-minx)*scale,y0+(p[1]*math.sqrt(3)/2-miny)*scale)
for t in cells:
 x,y=xy(t['p'])
 if x<35 or x>1365 or y<135 or y>950:continue
 c={0:'#4f6744',1:'#b59d61',2:'#b5514c'}[t['side']]
 if t['water']:c='#39748b'
 points=[(x+math.cos(math.radians(30+k*60))*scale/math.sqrt(3),y+math.sin(math.radians(30+k*60))*scale/math.sqrt(3)) for k in range(6)]
 d.polygon(points,fill=c,outline='#25382a')
 if t['trees']>0 and t['side']!=0:
  d.ellipse((x-2,y-2,x+2,y+2),fill='#234831')
for road in data['roads']:d.line([xy(p) for p in road],fill='#dfcab1',width=4)
labels={'hq':'H','wood':'Ho','sawmill':'Sä','quarry':'St','farm':'Ko','well':'W','fish':'Fi','mill':'Mü','bakery':'Bä','brewery':'Br','geo':'Ge','coal':'K','iron':'E','smelter':'Sch','smith':'We','armory':'Wa','barracks':'Ka','tower':'T','forester':'Fö','gold':'G','mint':'M'}
for k,bs in [('human',data['human']),('ai',data['ai'])]:
 for b in bs:
  x,y=xy(b['p']);color='#f6d775' if k=='human' else '#df534b'
  d.rounded_rectangle((x-10,y-10,x+10,y+10),radius=3,fill=color,outline='#fff4d8',width=2)
  d.text((x,y),labels.get(b['type'],b['type'][:2]),font=F(11,1),fill='#17251e',anchor='mm')
for x,c,t in [(50,'#b59d61','Spieler'),(280,'#b5514c','KI-Gebiet'),(520,'#4f6744','Neutral'),(760,'#dfcab1','KI-Straße')]:
 d.rectangle((x,972,x+30,994),fill=c);d.text((x+40,966),t,font=F(22),fill='#eee8d4')
im.save(root/'M6-KI-Testkarte.png')
