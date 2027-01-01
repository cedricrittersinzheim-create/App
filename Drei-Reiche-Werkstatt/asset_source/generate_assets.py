import bpy, math, random, json, os, sys, shutil
from mathutils import Vector
from collections import defaultdict
from pathlib import Path
ROOT=Path(__file__).parent
BASE=ROOT.parent
CAT=json.load(open(BASE/'catalogue.json'))
OUT=ROOT/'assets_m8'; OUT.mkdir(exist_ok=True)
PALETTES={
'alpine': {'wall':(.79,.72,.56),'stone':(.40,.42,.39),'roof':(.25,.33,.32),'wood':(.36,.20,.10),'trim':(.57,.33,.15),'cloth':(.63,.12,.08)},
'highland':{'wall':(.51,.48,.39),'stone':(.34,.34,.29),'roof':(.62,.44,.20),'wood':(.29,.26,.18),'trim':(.42,.34,.22),'cloth':(.17,.37,.31)},
'river':{'wall':(.76,.52,.33),'stone':(.58,.42,.27),'roof':(.61,.28,.15),'wood':(.36,.22,.11),'trim':(.79,.59,.32),'cloth':(.17,.43,.57)}}
COMMON={'iron':(.19,.22,.23),'dark':(.075,.054,.035),'glass':(.14,.28,.29),'grain':(.86,.64,.20),'green':(.22,.40,.14),'fruit':(.72,.20,.12),'white':(.83,.78,.62),'water':(.09,.38,.50),'flame':(1,.31,.025),'gold':(.92,.63,.09),'coal':(.065,.065,.067),'salt':(.85,.87,.79),'gem':(.18,.65,.56),'clay':(.68,.32,.20),'leather':(.54,.24,.11),'pink':(.74,.37,.29)}
# Original procedural color maps: tileable periodic material grain (no imported textures).
TEXTURE_CACHE={}
TEXTURE_KINDS=('roof','stone','wood','wall','trim','cloth','clay','leather','iron')
def grain_texture(c,m,col):
 key=(c,m)
 if key in TEXTURE_CACHE:return TEXTURE_CACHE[key]
 kind=next((k for k in TEXTURE_KINDS if m.startswith(k)),None)
 if kind is None:return None
 n=64;rng=random.Random(c+m+'texture');noise=[[rng.uniform(-1,1) for x in range(n)] for y in range(n)]
 pix=[]
 for y in range(n):
  for x in range(n):
   tx=2*math.pi*x/n;ty=2*math.pi*y/n
   coarse=(math.sin(3*tx+math.sin(2*ty))*.5+math.cos(3*ty-math.sin(tx))*.5)
   fleck=noise[y][x]
   if kind=='wood' or kind=='trim':
    ripple=math.sin(15*tx+.55*math.sin(3*ty)+.21*math.cos(7*ty));factor=1+.09*ripple+.055*coarse+.048*fleck
   elif kind=='roof':
    if c=='highland':factor=1+.10*math.sin(19*tx+.5*math.sin(2*ty))+.05*coarse+.05*fleck
    else:factor=1+.07*coarse+.085*fleck+.025*math.sin(11*tx)
   elif kind in ('stone','wall','clay'):
    spall=-.12 if fleck<-.92 else .04 if fleck>.93 else 0
    factor=1+.075*coarse+.085*fleck+spall
   elif kind=='cloth':factor=1+.04*math.sin(15*tx)+.04*math.sin(15*ty)+.03*fleck
   else:factor=1+.065*coarse+.06*fleck
   lin=[max(0,min(1,v*factor)) for v in col]
   # Byte image texture uses sRGB. Match the original linear base color.
   pix.extend([(12.92*v if v<.0031308 else 1.055*v**(1/2.4)-.055) for v in lin]+[1.])
 img=bpy.data.images.new('OriginalGrain_'+c+'_'+m,width=n,height=n,alpha=False,float_buffer=False)
 img.colorspace_settings.name='sRGB';img.pixels.foreach_set(pix);img.pack();TEXTURE_CACHE[key]=img
 return img

class Builder:
 def __init__(self,c,t):
  self.c,self.t=c,t; self.colors=PALETTES[c]|COMMON; self.colors.update({m+'Light':tuple(min(1,v*1.14+.025) for v in self.colors[m]) for m in ['roof','stone','wood','wall']}); self.colors.update({m+'Dark':tuple(v*.77 for v in self.colors[m]) for m in ['roof','stone','wood','wall']}); self.batches=defaultdict(lambda:[[],[]]);self.pivots={};self.rng=random.Random(c+t)
 def mesh(self,vs,fs,m,group='Body'):
  a,b=self.batches[(group,m)];i=len(a);a.extend(vs);b.extend([tuple(i+j for j in f) for f in fs])
 def box(self,x,y,z,w,d,h,m='wood',rz=0,group='Body'):
  co,si=math.cos(rz),math.sin(rz);vs=[(x+u*co-v*si,y+u*si+v*co,z+s) for s in [0,h] for u,v in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]];self.mesh(vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m,group)
 def cyl(self,x,y,z,r,h,m='wood',n=10,r2=None,axis='z',group='Body'):
  r2=r if r2 is None else r2;vs=[]
  for a,rr in [(0,r),(h,r2)]:
   for i in range(n):
    p=rr*math.cos(2*math.pi*i/n);q=rr*math.sin(2*math.pi*i/n);vs.append((x+p,y+q,z+a) if axis=='z' else ((x+p,y+a,z+q) if axis=='y' else (x+a,y+p,z+q)))
  fs=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)];self.mesh(vs,fs,m,group)
 def beam(self,a,b,r=.075,m='wood',group='Body'):
  av,bv=Vector(a),Vector(b);d=bv-av;u=d.cross(Vector((0,0,1)))
  if u.length<.01:u=d.cross(Vector((0,1,0)))
  u.normalize();v=d.normalized().cross(u);vs=[tuple(p+r*(math.cos(i*math.pi/3)*u+math.sin(i*math.pi/3)*v)) for p in (av,bv) for i in range(6)];self.mesh(vs,[(5,4,3,2,1,0),(6,7,8,9,10,11)]+[(i,(i+1)%6,(i+1)%6+6,i+6) for i in range(6)],m,group)
 def rock(self,x,y,z,s,m='stone'):
  n=5;vs=[(x+s*math.cos(i*2*math.pi/n),y+s*.82*math.sin(i*2*math.pi/n),z) for i in range(n)]+[(x+s*.72*math.cos(i*2*math.pi/n+.25),y+s*.6*math.sin(i*2*math.pi/n+.25),z+s*.65) for i in range(n)]+[(x+s*.12,y-s*.11,z+s*1.05)];self.mesh(vs,[tuple(reversed(range(n)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]+[(n+i,n+(i+1)%n,2*n) for i in range(n)],m)
 def roof(self,x,y,z,w,d,rise,material='roof'):
  w*=1.13;d*=1.13
  if self.c=='river' and material=='roof' and self.t not in ['mill','tower','scouttower','fortress']:
   # Adobe/brick terraces and stepped parapet blocks, not another timber gable.
   self.box(x,y,z,w,d,.19,'clay');self.box(x,y,z+.18,w*.93,d*.93,.07,'trim')
   for u in (-1,1):
    self.box(x+u*w*.47,y,z+.2,.13,d,.27,'wall');self.box(x,y+u*d*.47,z+.2,w,.13,.27,'wall')
    for i in range(5):self.box(x+u*w*.47,y+(-.37+i*.185)*d,z+.47,.17,.13,.08,'trim')
   if self.t in ['hq','brewery','distillery','bakery','cheese','brickworks']:
    self.box(x,y+.10,z+.24,w*.62,d*.56,.31,'wall');self.box(x,y+.10,z+.55,w*.68,d*.62,.14,'clay');self.box(x,y+.10,z+.68,w*.61,d*.56,.06,'trim')
   return
  if self.c=='highland':prof=[(-w/2,0),(-w*.36,rise*.55),(0,rise),(w*.36,rise*.55),(w/2,0)]
  else:prof=[(-w/2,0),(0,rise),(w/2,0)]
  vs=[(x+u,y+v,z+h) for v in [-d/2,d/2] for u,h in prof];n=len(prof);self.mesh(vs,[tuple(range(n)),tuple(reversed(range(n,n*2)))]+[(i,i+1,i+1+n,i+n) for i in range(n-1)],material)
  if material=='cloth':
   for a in range(1,5):
    u=(a/5-.5)*w;h=rise*(1-abs(u)/(w/2))+.025;self.beam((x+u,y-d/2,z+h),(x+u,y+d/2,z+h),.025,'trim')
   return
  # Small overlapped actual geometric shingles or thatch courses, varying shade and seam pitch.
  for i in range(n-1):
   u0,h0=prof[i];u1,h1=prof[i+1];rows=max(2,int(abs(u1-u0)/.24))
   for rr in range(rows):
    q0=rr/rows;q1=min(1.,(rr+1.12)/rows);a0=u0+(u1-u0)*q0;a1=u0+(u1-u0)*q1;z0=h0+(h1-h0)*q0+.035;z1=h0+(h1-h0)*q1+.055
    cols=max(3,int(d/(.38 if self.c=='alpine' else .26)));dy=d/cols
    for cc in range(cols):
     yy=y-d/2+cc*dy;eps=self.rng.uniform(-.012,.025)
     m=self.rng.choices(['roof','roofLight','roofDark'],weights=[7,2,1])[0]
     gap=.012 if self.c=='alpine' else .004
     self.mesh([(x+a0,yy+gap,z+z0+eps),(x+a1,yy+gap,z+z1+eps),(x+a1,yy+dy-gap,z+z1+eps),(x+a0,yy+dy-gap,z+z0+eps)],[(0,1,2,3)],m)
     if self.c=='highland' and cc%2==0:self.beam((x+a0,yy+dy*.5,z+z0+.025),(x+a1,yy+dy*.5,z+z1+.03),.013,'roofLight')
  for side in (-1,1):
   self.beam((x+side*w/2,y-d/2,z),(x+side*w/2,y+d/2,z),.07,'trim')
   self.beam((x+side*w/2,y-d/2,z),(x,y-d/2,z+rise),.078,'wood')
   self.beam((x+side*w/2,y+d/2,z),(x,y+d/2,z+rise),.065,'wood')
  self.beam((x,y-d/2,z+rise),(x,y+d/2,z+rise),.073,'trim')
 def house(self,x,y,w,d,h,kind='house',door=True):
  self.box(x,y,0,w+.12,d+.12,.23,'stone');self.box(x,y,.23,w,d,h-.23,'wall')
  # Structural joints, masonry/stucco panels, rear and side openings in every culture.
  if self.c=='river':
   for j in range(4):self.box(x,y,.28+j*(h-.3)/4,w+.03,d+.03,.025,'wallDark')
   for u in (-1,1):
    self.box(x+u*w*.46,y-d*.52,.14,.15,.15,h-.12,'trim');self.box(x+u*w*.46,y+d*.52,.14,.15,.15,h-.12,'trim')
    for j in range(3):self.box(x+u*w*.505,y+(j-1)*d*.26,.25,.04,d*.19,.16,'wallLight')
  elif self.c=='alpine':
   for side in (-1,1):
    for u in (-1,1):
     self.box(x+u*w*.44,y+side*d*.52,.2,.13,.14,h-.18,'wood');self.beam((x+u*w*.43,y+side*d*.53,h*.42),(x+u*w*.09,y+side*d*.53,h*.86),.055,'wood')
    self.box(x,y+side*d*.51,h*.58,w,.09,.13,'wood')
    self.box(x+side*w*.51,y,h*.58,.09,d,.13,'wood');self.beam((x+side*w*.52,y-d*.45,h*.4),(x+side*w*.52,y+d*.05,h*.85),.055,'wood')
    self.beam((x+side*w*.52,y+d*.45,h*.4),(x+side*w*.52,y-d*.05,h*.85),.055,'wood')
   for i in range(4):
    xx=x-w*.44+i*w*.29;self.box(xx,y,.21,.045,d+.005,.12,'stoneDark')
  else:
   # Rough fieldstones on all four facades; uneven staggered joints and sizes.
   for side in (-1,1):
    for j in range(int(h/.29)):
     for i in range(max(2,int(w/.36))):
      xx=x-w/2+.19+i*.34+(j%2)*.08
      if xx<x+w/2-.08:self.box(xx,y+side*d*.506,.25+j*.28,self.rng.uniform(.25,.34),self.rng.uniform(.06,.12),.20,self.rng.choice(['stone','stone','stoneLight','stoneDark']))
     for i in range(max(2,int(d/.36))):
      yy=y-d/2+.18+i*.34+(j%2)*.08
      if yy<y+d/2-.08:self.box(x+side*w*.509,yy,.25+j*.28,.08,self.rng.uniform(.25,.33),.20,self.rng.choice(['stone','stone','stoneLight','stoneDark']))
  if door:
   self.box(x,y-d*.517,.2,w*.27,.10,h*.62,'dark');self.box(x,y-d*.54,.2,w*.21,.09,h*.55,'wood');self.box(x+.06,y-d*.60,h*.41,.05,.05,.07,'iron');self.box(x,y-d*.58,.07,w*.29,.30,.15,'stone')
   for i in range(3):self.box(x+(-1+i)*w*.055,y-d*.60,.23,.025,.02,h*.49,'woodLight')
   self.box(x,y-d*.61,h*.47,w*.22,.035,.065,'iron')
  for side in (-1,1):
   for u in (-1,1):
    self.box(x+u*w*.31,y+side*d*.52,h*.56,w*.17,.105,h*.23,'dark');self.box(x+u*w*.31,y+side*d*.58,h*.59,w*.12,.04,h*.16,'glass');self.box(x+u*w*.31,y+side*d*.61,h*.57,.035,.035,h*.19,'trim');self.box(x+u*w*.31,y+side*d*.62,h*.54,w*.21,.10,.045,'trim')
    if self.c=='alpine':
     self.box(x+u*w*.31-w*.105,y+side*d*.57,h*.57,w*.055,.045,h*.20,'cloth');self.box(x+u*w*.31+w*.105,y+side*d*.57,h*.57,w*.055,.045,h*.20,'cloth')
   self.box(x+side*w*.52,y,h*.57,.10,d*.18,h*.21,'dark');self.box(x+side*w*.58,y,h*.59,.04,d*.13,h*.16,'glass');self.box(x+side*w*.61,y,h*.58,.035,.035,h*.18,'trim');self.box(x+side*w*.62,y,h*.55,.11,d*.21,.045,'trim')
  rise=(.9 if self.c=='alpine' else .65 if self.c=='highland' else .52)*w*.44
  self.roof(x,y,h,w,d,rise)
 def fence(self,x0,y0,x1,y1,h=.65):
  for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]:
   n=max(1,int(math.dist(a,b)/.8))
   for i in range(n):
    q=i/n;self.box(a[0]+(b[0]-a[0])*q,a[1]+(b[1]-a[1])*q,0,.13,.13,h,'wood')
   for z in [h*.38,h*.84]:self.beam((a[0],a[1],z),(b[0],b[1],z),.055,'trim')
 def barrel(self,x,y,z=0,m='wood'):
  self.cyl(x,y,z,.27,.12,m,12,.31);self.cyl(x,y,z+.12,.31,.35,m,12,.28);self.cyl(x,y,z+.47,.28,.07,m,12);self.cyl(x,y,z+.1,.315,.045,'iron',12);self.cyl(x,y,z+.39,.30,.035,'iron',12)
 def crate(self,x,y,z=0,m='wood'):
  self.box(x,y,z,.58,.54,.42,m)
  for u in (-1,1):self.box(x+u*.25,y,z+.02,.07,.58,.4,'trim')
  self.beam((x-.26,y-.29,z+.04),(x+.26,y-.29,z+.38),.045,'trim')
 def stock(self,m,x=1.8,y=-1.9):
  for i in range(5):self.rock(x+(i%3)*.31,y+(i//3)*.3,0,.20 if i%2 else .27,m)
 def wheel(self,x,y,z,r,name):
  self.pivots[name]=(x,y,z);self.cyl(x,y-.07,z,r,.14,'wood',16,r,axis='y',group=name);self.cyl(x,y-.12,z,r*.82,.24,'trim',16,axis='y',group=name)
  # Wheel with contrast spokes and paddles; disc backing reads at distant camera.
  for i in range(8):
   a=i*math.pi/4;self.beam((x,y-.15,z),(x+r*.94*math.cos(a),y-.15,z+r*.94*math.sin(a)),.044,'dark',name)
   self.box(x+r*math.cos(a),y,z+r*math.sin(a)-.07,.24,.36,.15,'wood',group=name)
 def oven(self,x,y,z=0,r=.67):
  self.cyl(x,y,z,r,.7,'stone',12,r*.96);self.cyl(x,y,z+.7,r*.96,.35,'clay',12,r*.35);self.box(x,y-r*.94,z+.15,r*.90,.13,.47,'dark');self.box(x,y-r,z+.15,r*.63,.12,.24,'flame');self.cyl(x+.28,y+.16,z+.90,.18,.9,'stone',8,.16)
 def animal(self,x,y,kind):
  m={'pig':'pink','sheep':'white','goat':'white','ox':'leather'}[kind];s=.56 if kind=='ox' else .38
  self.cyl(x-s*.6,y,.38,s,.95 if kind=='ox' else .60,m,8,axis='x');self.rock(x+s*1.4,y,.45,s*.54,'dark' if kind in ['sheep','goat'] else m)
  for u in (-1,1):
   for v in (-1,1):self.box(x+u*s*.54,y+v*s*.53,0,.10,.10,.43,'dark' if kind!='pig' else m)
  if kind in ['goat','ox']:
   for v in (-1,1):self.beam((x+s*1.4,y+v*.12,.62),(x+s*1.5,y+v*.3,.94),.045,'white')
 def canopy(self,x,y,w,d,h):
  for u in (-1,1):
   for v in (-1,1):self.box(x+u*w*.43,y+v*d*.43,0,.13,.13,h,'wood')
  self.roof(x,y,h,w,d,.38,'cloth')
 def chimney(self,x,y,h):
  self.box(x,y,0,.45,.43,h,'stone');self.box(x,y,h-.05,.56,.52,.11,'trim');self.box(x,y,h+.05,.30,.28,.01,'dark')
 def design(self):
  t=self.t;c=self.c
  if t=='hq':
   self.house(0,.35,3.8,3.3,2.4);self.house(-1.95,.5,1.3,2.6,1.8);self.house(1.95,.5,1.3,2.6,1.75);self.box(0,-1.7,.1,2.4,.9,.20,'stone');self.cyl(0,-1.8,.3,.06,2.5,'wood',8);self.box(.35,-1.8,2.32,.68,.07,.40,'cloth');self.crate(-1.65,-1.75);self.barrel(1.64,-1.75)
  elif t in ('tower','guardhut','fortress','scouttower'):
   if t=='fortress':
    self.house(0,.35,3.0,2.7,2.1)
    for x in (-2.0,2.0):
     for y in (-1.6,1.7):
      self.cyl(x,y,0,.68,2.25,'stone',8,.56);self.cyl(x,y,2.1,.78,.22,'trim',8);self.cyl(x,y,2.34,.72,.55,'roof',8,0)
    for x,y,w,d in [(0,-1.8,3.5,.30),(0,1.95,3.5,.3),(-2.2,0,.3,2.7),(2.2,0,.3,2.7)]:
     self.box(x,y,0,w,d,1.35,'stone')
     for i in range(4):self.box(x+(i-1.5)*w/4,y,1.35,.24,.24,.28,'stone')
    self.box(0,-2.0,0,.9,.12,.95,'dark')
   elif t=='guardhut':
    self.house(0,.3,2.6,2.0,1.45);self.fence(-2.1,-2.0,2.1,1.9,.85);self.beam((-.6,-1.7,.3),(.6,-1.7,1.1),.065,'iron')
   else:
    h=4.5 if t=='scouttower' else 3.2;w=1.6 if t=='scouttower' else 2.4
    if t=='scouttower':
     for x in (-w/2,w/2):
      for y in (-w/2,w/2):self.beam((x,y,0),(x*.7,y*.7,h),.13,'wood')
     for u in (-1,1):self.beam((u*w/2,-w/2,.2),(-u*w*.35,-w*.35,h-.2),.075,'wood')
     self.box(0,0,h-.6,1.75,1.75,.2,'wood');self.fence(-.87,-.87,.87,.87,1.1)
    else:
     self.cyl(0,0,0,w/2,h,'stone',8,w*.42);self.box(0,-w*.47,.1,.56,.13,1.05,'dark')
     for i in range(3):self.box(0,-w*.44,h-.8-i*.66,.17,.13,.43,'dark')
    self.roof(0,0,h,w*1.2,w*1.05,.72);self.cyl(0,0,h+.5,.045,.85,'wood',8);self.box(.35,0,h+1.18,.66,.05,.28,'cloth')
  elif t in ('coal','iron','gold','graniteMine','saltMine','gemMine'):
   ore={'coal':'coal','iron':'iron','gold':'gold','graniteMine':'stone','saltMine':'salt','gemMine':'gem'}[t]
   # Different geologic profiles and tunnel mouth; rail cart and spoil are unmistakable.
   h={'coal':2.1,'iron':2.8,'gold':2.45,'graniteMine':1.8,'saltMine':2.25,'gemMine':2.9}[t]
   for i in range(13):
    x=(i%5-2)*.68;y=.1+(i//5)*.64;self.rock(x,y,0,.86 if i<5 else .77,'stone')
   self.rock(0,1.1,.55,h*.59,'stone');self.box(0,-.52,.05,1.36,.62,1.40,'dark')
   for x in (-.77,.77):self.box(x,-.86,0,.19,.25,1.73,'wood')
   self.box(0,-.86,1.55,1.73,.27,.25,'trim')
   for j in range(5):self.box(0,-1.03-j*.28,.01,1.1,.10,.07,'wood')
   for x in (-.36,.36):self.box(x,-1.69,.09,.07,1.55,.09,'iron')
   self.box(.15,-1.85,.19,.67,.67,.32,'wood');self.stock(ore,.26,-1.9);self.stock(ore,1.68,-1.1)
   for i in range(4):self.rock(-1.65+i*.32,-.25+i*.12,.35+i*.15,.20,ore)
   if t in ['gold','gemMine']:self.canopy(1.75,1.4,1.3,1.4,1.3);self.crate(1.7,1.3)
   if t=='saltMine':self.box(-1.75,1.15,.02,1.25,1.0,.13,'wood');self.stock('salt',-2.0,1.0)
   if t=='graniteMine':self.box(1.76,1.0,0,1.05,1,.6,'stone');self.beam((1.7,1.2,.6),(1.2,1.2,2.35),.11,'wood')
  elif t=='well':
   self.cyl(0,0,0,1.2,.68,'stone',14);self.cyl(0,0,.69,1.03,.035,'water',14);self.cyl(0,0,.72,.20,.12,'wood');self.canopy(0,0,2.3,2.0,2.25);self.beam((-.95,0,1.65),(.95,0,1.65),.11,'wood');self.beam((0,0,1.65),(0,0,.84),.025,'dark');self.barrel(1.4,-1.25)
  elif t in ['farm','pig','sheep','shepherd','dairy','oxstable']:
   self.house(-.9,1.08,2.7,2.1,2.05 if t=='farm' else 1.49);self.fence(-2.25,-2.2,2.1,.1,.53)
   if t=='farm':
    self.canopy(1.48,.93,1.3,1.76,1.65);self.box(1.46,.92,.05,1.02,1.15,.42,'grain');self.cyl(1.57,1.67,.43,.33,.79,'grain',10);self.box(-.9,-.08,.25,1.04,.18,1.02,'wood');self.beam((-1.4,-.23,.4),(-.42,-.23,1.14),.045,'trim')
    for j in range(4):
     self.box(-1.74+j*1.05,-1.11,.02,.72,1.65,.10,'clay')
     for i in range(6):
      x=-1.74+j*1.05+(i%2-.5)*.29;y=-1.75+(i//2)*.54;self.beam((x,y,.11),(x+.07,y,.52),.035,'green');self.rock(x+.07,y,.43,.12,'grain')
    self.barrel(1.7,1.3,'0' if False else 0)
   else:
    kind={'pig':'pig','sheep':'sheep','shepherd':'sheep','dairy':'goat','oxstable':'ox'}[t]
    for x,y in [(-1.25,-1.4),(.05,-.8),(1.25,-1.65)]:self.animal(x,y,kind)
    self.box(1.38,.35,.12,1.2,.58,.17,'wood');self.box(1.38,.35,.28,.95,.39,.11,'grain')
    if t=='shepherd':self.cyl(1.7,1.4,0,.7,1.25,'stone',10);self.cyl(1.7,1.4,1.25,.78,.64,'roof',10,0)
    if t=='dairy':self.canopy(1.38,1.3,1.7,1.5,1.3);self.barrel(1.4,1.05,0,'white')
    if t=='oxstable':self.canopy(1.4,1.1,2,2,1.85);self.wheel(1.4,-.02,.65,.48,'CartWheel')
  elif t in ['wood','forester','sawmill','quarry','clay','fish','geo','hunter','irrigation']:
   if t=='geo':
    for u in (-1,1):self.beam((u*1.45,-1.1,0),(0,-1.1,1.9),.06,'wood');self.beam((u*1.45,1.4,0),(0,1.4,1.9),.06,'wood')
    self.mesh([(-1.45,-1.1,.04),(0,-1.1,1.9),(1.45,-1.1,.04),(-1.45,1.4,.04),(0,1.4,1.9),(1.45,1.4,.04)],[(0,1,4,3),(1,2,5,4),(3,4,5)],'cloth');self.crate(-1.2,-1.65);self.stock('iron',1.25,-1.55);self.beam((1.3,1.65,0),(1.3,1.65,1.5),.05,'wood')
   elif t=='fish':
    self.house(-.75,.9,2.4,2,1.42);self.box(0,-1.21,.08,4.2,1.5,.18,'wood')
    for i in range(8):self.box(-1.94+i*.55,-1.21,.29,.035,1.48,.018,'dark')
    self.cyl(1.1,-1.55,.28,.32,1.1,'wood',6,.22,axis='x');self.beam((-1.7,-1.7,.3),(-1.7,-1.7,1.5),.07,'wood');self.beam((-.55,-1.7,.3),(-.55,-1.7,1.5),.07,'wood')
    for i in range(4):self.beam((-1.65+i*.3,-1.7,1.4),(-1.65+i*.3,-1.7,.65),.023,'trim')
    self.barrel(1.45,.65);self.rock(.3,-1.05,.28,.22,'iron')
   elif t=='irrigation':
    self.box(0,0,0,4.6,1.5,.31,'stone');self.box(0,0,.31,4.2,1.08,.04,'water');self.wheel(.32,-.65,1.05,1.0,'WaterWheel');self.canopy(0,.75,2.2,2.1,2.25)
    for i in range(4):self.box(-1.9+i*.65,-1.14,.02,.16,1.2,.08,'water')
   elif t=='quarry':
    self.canopy(-1.25,1.0,1.6,1.7,1.8)
    for i in range(7):self.rock(.7+(i%3)*.46,.17+(i//3)*.58,.08,.56,'stone')
    for x,y in [(-1.3,-1.15),(-.5,-1.47),(.31,-1.25)]:self.box(x,y,0,.59,.55,.49,'stone')
    self.beam((1.6,1.5,0),(1.6,1.5,2.1),.12,'wood');self.beam((1.6,1.5,2.05),(1.6,-.6,2.05),.09,'wood');self.beam((1.6,-.6,2.05),(1.6,-.6,.65),.022,'dark')
   elif t=='clay':
    self.house(-1.45,1.2,1.65,1.5,1.28);self.box(.55,-.25,.02,3.3,2.55,.11,'clay');self.box(.55,-.25,.13,2.8,1.98,.12,'water');self.box(.55,-.25,.25,2.3,1.48,.06,'clay');self.stock('clay',1.8,-1.8);self.crate(-1.6,-1.6,'0' if False else 0,'clay')
   else:
    self.house(-.70,.96,2.2 if t=='wood' else 2.85,1.75 if t=='wood' else 2.35,1.30 if t=='wood' else 1.55)
    if t=='wood':
     self.canopy(1.04,1.03,1.55,2.15,1.52);self.box(1.04,1.02,.16,1.35,1.62,.12,'trim')
     for i in range(3):self.cyl(.55+i*.42,.63,.36,.19,.95,'wood',9,axis='y');self.cyl(.55+i*.42,.60,.36,.16,.03,'woodLight',9,axis='y')
    if t=='forester':
     for i in range(8):
      x=-1.8+(i%4)*1.13;y=-1.75+(i//4)*.68;self.box(x,y,0,.62,.56,.10,'clay');self.cyl(x,y,.1,.05,.35,'wood',6);self.cyl(x,y,.29,.24,.42,'green',7,0)
    elif t=='hunter':
     self.canopy(1.6,.95,1.2,1.9,1.6);self.beam((1.3,-1.7,0),(1.3,-1.7,1.3),.06,'wood');self.beam((2.1,-1.7,0),(2.1,-1.7,1.3),.06,'wood');self.beam((1.3,-1.7,1.3),(2.1,-1.7,1.3),.07,'wood');self.box(1.7,-1.7,.45,.62,.05,.7,'leather');self.crate(-1.2,-1.15)
    else:
     for i in range(4):self.cyl(-1.67+i*.63,-1.5,.22,.23,1.27,'wood',10,axis='y');self.cyl(-1.67+i*.63,-1.53,.22,.20,.035,'trim',10,axis='y')
     if t=='wood':self.rock(1.68,-1.52,0,.40,'wood');self.beam((1.68,-1.52,.4),(1.93,-1.50,1.18),.06,'wood');self.box(1.96,-1.50,1.08,.34,.09,.20,'iron')
     else:
      self.canopy(1.52,1.1,1.4,2,1.65);self.wheel(1.46,-.08,.87,.75,'SawWheel');self.box(0,-.38,.50,1.7,.65,.12,'trim');self.box(0,-.38,.55,.10,.58,.44,'iron')
  elif t=='mill':
   self.cyl(0,.32,0,1.34,2.65,'stone',12,.88);self.cyl(0,.32,2.65,1.04,.95,'roof',12,0);self.box(0,-.92,.1,.59,.13,1.15,'dark');self.pivots['MillSails']=(0,-1.07,2.34)
   for i in range(4):
    a=i*math.pi/2+.45;dx,dz=math.cos(a),math.sin(a);self.beam((0,-1.07,2.34),(dx*1.94,-1.07,2.34+dz*1.94),.09,'wood','MillSails');self.mesh([(dx*.70,-1.08,2.34+dz*.70),(dx*1.94,-1.08,2.34+dz*1.94),(dx*1.94-dz*.53,-1.08,2.34+dz*1.94+dx*.53),(dx*.70-dz*.53,-1.08,2.34+dz*.70+dx*.53)],[(0,1,2,3)],'white','MillSails')
   self.barrel(1.72,-1.3);self.crate(-1.6,-1.45,'0' if False else 0,'grain')
  elif t in ('smelter','smith','armory','mint','brickworks','bakery','brewery','distillery','curing','butcher','cheese','weaver','tannery','crossbow','bowmaker','barracks'):
   # Industrial silhouettes use separate workshop typology, roof and role station.
   if t=='smelter':
    self.house(-1.18,1.15,2.3,1.75,1.65);self.cyl(.85,.25,0,.88,2.25,'stone',10,.57);self.cyl(.85,.25,2.25,.68,.62,'iron',10,.47);self.box(.85,-.56,.36,.72,.13,.66,'dark');self.box(.85,-.64,.37,.49,.05,.36,'flame');self.stock('coal',-1.45,-1.8);self.stock('iron',1.53,-1.7)
   elif t=='brickworks':
    self.house(-1.32,1.1,1.7,1.8,1.4);self.oven(.83,.55,0,1.05)
    for i in range(8):self.box(-1.65+(i%4)*.72,-1.8+(i//4)*.50,0,.56,.32,.22,'clay')
   elif t in ['smith','armory','mint']:
    self.house(-.85,1.13,2.65 if t=='armory' else 1.98,2.0 if t=='armory' else 1.7,1.95 if t=='mint' else 1.45);self.canopy(.97,-.50,2.25,1.55,1.85)
    if t=='mint':self.cyl(-1.68,.74,0,.71,2.55,'stone',10,.57);self.cyl(-1.68,.74,2.55,.65,.62,'roof',10,0)
    elif t=='armory':self.box(-1.4,1.31,1.47,.62,.56,.67,'stone');self.box(-1.4,1.31,2.12,.75,.66,.1,'trim')
    else:self.chimney(-1.48,1.44,2.42);self.oven(1.28,.72,0,.63);self.box(.77,-1.20,.1,.47,.42,.54,'wood');self.box(.77,-1.2,.64,.75,.30,.16,'iron')
    if t=='armory':
     for i in range(3):self.beam((-1.45+i*.47,-1.5,.15),(-1.45+i*.47,-1.5,1.36),.047,'iron');self.beam((-1.65+i*.47,-1.5,.43),(-1.25+i*.47,-1.5,.43),.045,'gold')
    elif t=='mint':
     self.cyl(-1.55,-1.35,.05,.44,.61,'wood',10);self.cyl(-1.55,-1.35,.66,.36,.15,'iron',10);self.cyl(-1.55,-1.35,.82,.16,.09,'gold',12)
     for i in range(5):self.cyl(-.77+i*.17,-1.47,.10,.08,.04,'gold',10)
    else:
     for i in range(3):self.beam((-1.8+i*.36,-1.4,.1),(-1.8+i*.36,-1.4,.83),.06,'wood');self.box(-1.8+i*.36,-1.4,.83,.26,.10,.13,'iron')
   elif t=='barracks':
    self.house(0,.8,4.0,2.4,1.8);self.fence(-2.2,-2.0,2.2,-.55,.65)
    for x in (-1.4,0,1.4):self.cyl(x,-1.35,0,.11,1.1,'wood',8);self.box(x,-1.35,1.02,.48,.33,.32,'cloth')
   else:
    self.house(-.75,.83,2.9,2.35,2.10 if t in ['brewery','distillery'] else 1.62);self.canopy(1.40,.77,1.8,2.0,1.65)
    if t=='brewery':
     self.cyl(1.45,1.33,0,.59,2.26,'wood',12,.55);self.cyl(1.45,1.33,2.26,.69,.59,'roof',12,0);self.cyl(1.45,1.33,.68,.60,.07,'iron',12);self.cyl(1.45,1.33,1.8,.60,.07,'iron',12)
    elif t=='distillery':self.chimney(-1.43,1.37,3.04);self.cyl(1.45,1.2,0,.48,1.73,'stone',10,.42)
    if t in ['bakery','curing','butcher','cheese']:
     self.box(0,-1.35,.1,2.4,.6,.46,'wood');self.box(0,-1.35,.57,2.5,.72,.11,'trim')
     if t=='bakery':
      self.oven(1.55,.37);self.stock('grain',-1.7,-1.9)
      for i in range(4):self.rock(-.8+i*.4,-1.3,.68,.16,'grain')
     elif t=='curing':
      self.barrel(1.65,.55)
      for i in range(4):self.rock(-.7+i*.42,-1.3,.68,.17,'salt')
     elif t=='butcher':
      self.beam((1.35,-1.6,0),(1.35,-1.6,1.75),.08,'wood');self.beam((2.0,-1.6,0),(2.0,-1.6,1.75),.08,'wood');self.beam((1.35,-1.6,1.75),(2,-1.6,1.75),.075,'wood');self.box(1.7,-1.6,.87,.32,.12,.57,'leather');self.box(-.45,-1.35,.68,.23,.15,.13,'iron')
     else:
      for i in range(5):self.cyl(-.8+i*.4,-1.3,.68,.17,.12,'grain',10)
      self.barrel(1.6,-.1,0,'white')
    elif t in ['brewery','distillery']:
     for i in range(3):self.barrel(-1.65+i*.68,-1.43)
     self.cyl(1.35,.23,0,.48,1.3,'wood' if t=='brewery' else 'gold',12,.35);self.cyl(1.35,.23,1.3,.35,.38,'gold',12,.17);self.beam((1.35,.23,1.68),(1.83,.23,1.85),.08,'iron');self.beam((1.83,.23,1.85),(1.83,.23,.8),.07,'iron')
    elif t in ['weaver','tannery']:
     self.beam((.45,-1.45,0),(.45,-1.45,1.65),.10,'wood');self.beam((1.97,-1.45,0),(1.97,-1.45,1.65),.10,'wood');self.beam((.45,-1.45,1.65),(1.97,-1.45,1.65),.10,'wood');self.box(1.2,-1.45,.48,1.35,.07,1.0,'cloth' if t=='weaver' else 'leather')
     if t=='weaver':
      for i in range(9):self.beam((.55+i*.16,-1.50,.5),(.55+i*.16,-1.5,1.62),.017,'white')
     else:self.barrel(-1.6,-1.4,0,'clay')
    elif t in ['bowmaker','crossbow']:
     self.box(1.2,-.15,.46,1.4,.62,.15,'wood')
     for i in range(3):
      x=-1.6+i*.63;self.beam((x,-1.55,.16),(x+.28,-1.55,.75),.045,'trim');self.beam((x+.28,-1.55,.75),(x,-1.55,1.34),.045,'trim');self.beam((x,-1.55,.16),(x,-1.55,1.34),.013,'white')
      if t=='crossbow':self.beam((x+.28,-1.55,.75),(x+.28,-2.1,.75),.055,'wood')
  else:raise ValueError(t)
  # Unique finishing detail: culture-shaped entry plaque + grounded material props.
  self.box(-2.18,-2.0,0,.07,.07,.72,'wood');self.box(-2.18,-2.0,.63,.55,.09,.23,'cloth')
 def export(self,path):
  bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
  root=bpy.data.objects.new('Structure_'+self.t,None);bpy.context.collection.objects.link(root)
  groups={}
  for name,p in self.pivots.items():
   o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.parent=root;o.location=p;groups[name]=o
  # Material batching keeps every static material to one draw mesh.
  mats={};allvs=[];faces=0
  for (g,m),(verts,polys) in self.batches.items():
   allvs+=verts;faces+=sum(len(f)-2 for f in polys)
   if m not in mats:
    mat=bpy.data.materials.new(self.c+'_'+m);mat.diffuse_color=(*self.colors[m],1);mat.use_nodes=True;bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*self.colors[m],1);bs.inputs['Roughness'].default_value=.82;bs.inputs['Metallic'].default_value=.40 if m in ['iron','gold'] else 0;mat.use_backface_culling=False;mats[m]=mat
    image=grain_texture(self.c,m,self.colors[m])
    if image is not None:
     tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image;tex.interpolation='Linear';tex.extension='REPEAT';mat.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'].inputs[0] if False else bs.inputs['Base Color'])
   p=Vector(self.pivots.get(g,(0,0,0)));mesh=bpy.data.meshes.new(g+'_'+m);mesh.from_pydata([tuple(Vector(v)-p) for v in verts],[],polys);mesh.update()
   if any(m.startswith(k) for k in TEXTURE_KINDS):
    uv=mesh.uv_layers.new(name='MaterialGrain')
    for face in mesh.polygons:
     axis=max(range(3),key=lambda j:abs(face.normal[j]));dims=[j for j in range(3) if j!=axis]
     for li in face.loop_indices:
      v=mesh.vertices[mesh.loops[li].vertex_index].co+p;uv.data[li].uv=(v[dims[0]]*.86,v[dims[1]]*.86)
   o=bpy.data.objects.new(g+'_'+m,mesh);bpy.context.collection.objects.link(o);o.parent=groups.get(g,root);o.data.materials.append(mats[m])
  bounds=[[min(v[i] for v in allvs),max(v[i] for v in allvs)] for i in range(3)]
  path.parent.mkdir(parents=True,exist_ok=True);bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,export_yup=True,export_animations=False)
  return {'path':str(path.relative_to(ROOT)), 'width':bounds[0][1]-bounds[0][0],'depth':bounds[1][1]-bounds[1][0],'height':bounds[2][1]-bounds[2][0], 'bounds_blender':bounds,'triangles':faces,'mesh_groups':len(self.batches),'moving_nodes':list(self.pivots),'role':self.t,'culture':self.c,'source':'procedural original M8', 'material_grain_maps':sorted({m for g,m in self.batches if any(m.startswith(k) for k in TEXTURE_KINDS)})}

def glb_info(path,c,t):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(path));vs=[];tri=0;meshcount=0
 for o in bpy.context.scene.objects:
  if o.type=='MESH':
   vs.extend([tuple(o.matrix_world@Vector(v)) for v in o.bound_box]);o.data.calc_loop_triangles();tri+=len(o.data.loop_triangles);meshcount+=1
 b=[[min(v[i] for v in vs),max(v[i] for v in vs)] for i in range(3)]
 return {'path':str(path.relative_to(ROOT)), 'width':b[0][1]-b[0][0],'depth':b[1][1]-b[1][0],'height':b[2][1]-b[2][0],'bounds_blender':b,'triangles':tri,'mesh_groups':meshcount,'moving_nodes':['MillSails'] if t=='mill' else [],'role':t,'culture':c,'source':'existing original Alpha detailed model'}

manifest=[]
for culture,cat in CAT.items():
 for type,building in cat.items():
  if not building.get('enabled',True):continue
  path=OUT/culture/(type+'.glb')
  if culture=='alpine' and type in ('hq','bakery','mill','sawmill'):
   path.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(BASE/'assets'/culture/(type+'.glb'),path);rec=glb_info(path,culture,type)
  else:
   b=Builder(culture,type);b.design();rec=b.export(path)
  rec['name']=building['name'];rec['size']=building['size'];manifest.append(rec);print('BUILT',culture,type,rec['triangles'],flush=True)
(ROOT/'building_manifest.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False))
print('TOTAL',len(manifest),flush=True)
