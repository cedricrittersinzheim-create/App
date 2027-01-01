import json, math
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
root=Path(__file__).parent
im=Image.new('RGB',(1740,910),'#182720');d=ImageDraw.Draw(im)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(n,b=False):return ImageFont.truetype(bold if b else font,n)
d.text((55,25),'M5 · Eroberung eines feindlichen Postens',font=F(40,1),fill='#eee8d4')
d.text((55,82),'Tatsächliche Hex-Simulationsdaten, vor und nach dem getesteten Gefecht',font=F(24),fill='#c9d3c4')
for j,(stage,title) in enumerate([('before','Vor dem Angriff'),('after','Nach der Eroberung')]):
 data=json.loads((root/f'M5-territory-{stage}.json').read_text())
 cx,cy=data['start'];scale=17
 x0=435+j*870; y0=470
 def xy(p):
  q,r=p[0]-cx,p[1]-cy
  return (x0+(q+r*.5)*scale,y0+r*math.sqrt(3)/2*scale)
 d.text((55+j*870,145),title,font=F(27,1),fill='#eee8d4')
 for cell in data['cells']:
  x,y=xy(cell['p'])
  if x<35+j*870 or x>835+j*870 or y<200 or y>835:continue
  side=cell['side']
  color={0:'#58684d',1:'#b59d61',2:'#b5514c'}[side]
  if cell['water']:color='#357684'
  if not cell['seen']:color='#293832'
  points=[(x+math.cos(math.radians(30+k*60))*scale/math.sqrt(3),y+math.sin(math.radians(30+k*60))*scale/math.sqrt(3)) for k in range(6)]
  d.polygon(points,fill=color,outline='#25342b')
 for post in data['posts']:
  x,y=xy(post['p']); c={0:'#92988b',1:'#e3c56d',2:'#e4675b'}[post['side']]
  d.ellipse((x-9,y-9,x+9,y+9),fill=c,outline='white',width=2)
  d.text((x+12,y-10),str(post['garrison']),font=F(16,1),fill='white')
for x,c,t in [(70,'#b59d61','Eigenes Gebiet'),(330,'#b5514c','Feindgebiet'),(570,'#58684d','Neutral'),(780,'#293832','Nebel')]:
 d.rectangle((x,860,x+30,882),fill=c);d.text((x+40,852),t,font=F(22),fill='#eee8d4')
im.save(root/'M5-Gebietskarte-Testzustand.png')
