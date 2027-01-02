from geometry import *

PAL={
 'alpine':dict(tunics=['#536747','#8b5b3d','#6d6250','#476b65'],accent='#b5a783',hat='#454b38',pants='#655b4b'),
 'highland':dict(tunics=['#3d5270','#7c4038','#3f5e55','#585078'],accent='#b49c70',hat='#3c465c',pants='#514c43'),
 'river':dict(tunics=['#b9ac8d','#397d7b','#a17b4c','#c4b79c'],accent='#326f70',hat='#ad9465',pants='#8b8068')
}
UP=np.array([0.,0.,1.])
def zplane(z,sign=1):return (np.array([0.,0.,z]),UP*sign)

def dress(h):
 c=h.cfg;s=h.s;cu=c['culture'];i=c['index'];female=c['sex']=='female'
 pal=PAL[cu];tunic=hexrgb(pal['tunics'][i]);accent=hexrgb(pal['accent'])
 linen=hexrgb(['#c8bda4','#d0c5ad','#b8ad96','#c7baa0'][i])
 leather=hexrgb('#60432d');darkleather=hexrgb('#3e2c20')
 pants=hexrgb(pal['pants'])
 H=h.heads
 pelvis=H['pelvis'][2];neck=H['neck_01'][2]
 waist=H['spine_01'][2]+.035*s
 shoulder=H['upperarm_l'][2]
 knee=H['calf_l'][2]
 head=H['head']
 arm=h.w[:,M_ARM].sum(1);hand=h.w[:,M_HAND].sum(1)
 legs=h.w[:,M_LEG].sum(1);feet=h.w[:,M_FOOT].sum(1)
 hd=h.w[:,BI['head']]+h.w[:,BI['neck_01']]
 def fw(a,f):return float(np.mean(a[f['v']]))

 # Visible skin: face, neck and hands. Extend slightly underneath cuffs.
 upper=subset(h.body,lambda f:fw(hd,f)>.12 or np.mean(h.v[f['v'],2])>neck-.04*s)
 upper=clip(upper,[zplane(neck-.025*s)])
 h.add(upper)
 # Keep the complete upper body underneath the garments. Any opening around
 # the neckline then shows continuous skin instead of the hollow inside.
 concealed=subset(h.body,lambda f:fw(arm,f)<.8 and fw(hand,f)<.1 and
                  np.mean(h.v[f['v'],2])>shoulder-.18*s)
 inset=np.clip((neck-.005*s-concealed.v[:,2])/(.045*s),0,1)
 concealed.v=concealed.v-h.bn*(.004*s*inset[:,None])
 concealed=clip(concealed,[zplane(shoulder-.15*s),zplane(neck-.005*s,-1)])
 h.add(concealed)
 for side in ['l','r']:
  elbow=H['lowerarm_'+side];wrist=H['hand_'+side];axis=norm(wrist-elbow)
  length=np.linalg.norm(wrist-elbow)
  cut=elbow+axis*length*(.72 if cu=='river' else .83)
  signs=lambda f,side=side:(np.mean(h.v[f['v'],0])>0)==(side=='l')
  p=subset(h.body,lambda f,side=side,signs=signs: signs(f) and fw(arm,f)>.45 and
           (fw(hand,f)>.05 or np.dot(h.v[f['v']].mean(0)-elbow,H['hand_'+side]-elbow)>0))
  p=clip(p,[(cut-axis*.025*s,axis)])
  h.add(p)

  # Sleeves follow the anatomical arm, with relaxed cloth and fitted cuffs.
  sl=h.derived(lambda f,side=side,signs=signs:signs(f) and fw(arm,f)>.22 and fw(hand,f)<.5,
      .012,linen if cu in ['alpine','river'] else tuple(x*.85 for x in tunic),
      0 if cu in ['alpine','river'] else 1,
      planes=[(cut,-axis)],smoothing=4)
  # Cuffs
  d=norm(wrist-elbow)
  rel=h.v-cut
  near=(np.abs(rel@d)<.025*s)&(arm>.5)&((h.v[:,0]>0)==(side=='l'))
  pts=h.v[near]
  center=cut.copy()
  if len(pts):
   radial=pts-cut;radial-=np.outer(radial@d,d)
   radius=np.percentile(np.linalg.norm(radial,axis=1),70)+.015*s
  else:radius=.042*s
  u=norm(np.cross(d,[0,1,0]));q=np.cross(d,u)
  rows=[]
  for off,rr in [(-.035,1.04),(-.027,1.08),(0,1.0),(.004,.91)]:
   rows.append([center+d*off*s+(u*math.cos(t)+q*math.sin(t))*radius*rr for t in np.linspace(0,2*math.pi,16,endpoint=False)])
  h.grid(rows,tuple(np.array(linen)*.86),0,weights=rigid(64,{'lowerarm_'+side:.8,'hand_'+side:.2}))

  # Leather bracers for some workers and highlanders.
  if cu=='highland' or i==0:
   a=cut-d*.16*s;b=cut-d*.015*s
   br=h.derived(lambda f,signs=signs:signs(f) and fw(arm,f)>.5 and fw(hand,f)<.5,
      .021,leather,2,planes=[(a,d),(b,-d)],smoothing=3)

 # Trousers.
 trousers=h.derived(lambda f:fw(arm,f)<.3 and np.mean(h.v[f['v'],2])<waist+.06*s,
   .009,pants,1,planes=[zplane(.19*s),zplane(waist+.035*s,-1)],smoothing=3)
 trousers.tag='trousers'

 # Boots from CC0 MakeHuman footwear.
 boots=h.fitted('clothes/shoes03','Cloth')
 for f in boots.f:
  f['c']=darkleather if cu!='river' else leather
  f['k']=2
 # Remap footwear to tileable leather; original UVs are not suitable only if seams are present.
 for f in boots.f:
  ids=f['v'];center=boots.v[ids].mean(0)
  n=np.cross(boots.v[ids[1]]-boots.v[ids[0]],boots.v[ids[2]]-boots.v[ids[0]])
  ax=int(np.argmax(np.abs(n)))
  dims=[k for k in range(3) if k!=ax]
  f['uv']=[[float(boots.v[j,dims[0]]*4),float(boots.v[j,dims[1]]*4)] for j in ids]
 boots.v[:,2]-=min(0,float(boots.v[:,2].min()))
 h.add(boots)

 # Higher boot shafts.
 for side in ['l','r']:
  shaft=h.derived(lambda f,side=side: ((np.mean(h.v[f['v'],0])>0)==(side=='l')) and fw(legs,f)>.5 and fw(arm,f)<.2,
    .020,leather if cu=='river' else darkleather,2,
    planes=[zplane(.055*s),zplane((.39 if cu=='highland' else .33)*s,-1)],smoothing=5)
  top=(.39 if cu=='highland' else .33)*s
  band=h.derived(lambda f,side=side:((np.mean(h.v[f['v'],0])>0)==(side=='l')) and fw(legs,f)>.5,
    .025,hexrgb('#765338'),2,planes=[zplane(top-.035*s),zplane(top+.003*s,-1)],smoothing=4)

 # Upper tunic extracted from the body, smoothed into a looser garment.
 # Torso and shoulders share one continuous surface, avoiding jagged seams.
 head_only=h.w[:,BI['head']]
 torso_fn=lambda f:fw(hand,f)<.1 and fw(head_only,f)<.65 and np.mean(h.v[f['v'],2])>pelvis-.13*s
 fabric=1 if cu!='river' else 0
 sleeve_planes=[]
 for side in ['l','r']:
  aa=H['upperarm_'+side];bb=H['lowerarm_'+side];dd=norm(bb-aa)
  sleeve_planes.append((aa+dd*.105*s,-dd))
 top=h.derived(torso_fn,.016,tunic,fabric,
   planes=[zplane(waist-.025*s),zplane(neck+.003*s,-1)],smoothing=8,
   arm_planes=list(zip([1,-1],sleeve_planes)))


 # Lower tunic / dress / kilt.
 hem=(knee+.015*s) if not female else (knee-.25*s)
 if cu=='highland' and not female:hem=knee+.015*s
 if cu=='river' and female:hem=.25*s
 if cu=='highland' and female:hem=.30*s
 skirt_color=tunic
 skirt_fabric=fabric
 if cu=='highland':
  skirt_color=hexrgb('#536786') if i in [0,3] else hexrgb('#92544a')
  skirt_fabric=3

 def torso_ring(z,extra=.025,flare=0):
  # Below hips, use the hip dimensions so the garment hangs rather than splitting.
  zz=max(z,pelvis-.035*s)
  r=h.section(zz)
  return r['rx']+extra*s+flare, r['ry']+extra*s+flare*.72, r['cy']

 def skirt_point(z,t,extra=.026,flaremax=None):
  if flaremax is None:flaremax=(.065 if female else .047)*s
  f=np.clip((waist-z)/max(.1,waist-hem),0,1)
  rx,ry,cy=torso_ring(z,extra,flaremax*f**1.15)
  # Keep skirt outside thighs and hips.
  f=float(f)
  wave=math.sin(t*(16 if cu=='highland' else 11)+i+.65*math.sin(t*3+f*2))
  secondary=.35*math.sin(t*7-i*.8+f*3)
  fold=(.010 if cu!='highland' else .012)*s*(wave+secondary)/1.2*(.20+.80*f**.8)
  # Softer hem and slightly uneven hanging length.
  hem_drop=f**3*.012*s*(.5+.5*math.sin(t*5+i))
  return np.array([(rx+fold)*math.sin(t),cy-(ry+fold)*math.cos(t),z-hem_drop])

 nc=40
 zs=np.linspace(hem,waist+.015*s,13)
 rows=[[skirt_point(z,t) for t in np.linspace(0,2*math.pi,nc,endpoint=False)] for z in zs]
 cw=lambda v:h.coat_weights(v,hem,neck)
 h.grid(rows,skirt_color,skirt_fabric,weights=cw)

 # Concealed upper trousers are removed; the remaining portion tucks inside.
 for part in h.parts:
  if getattr(part,'tag','')=='trousers':
   cut=clip(part,[zplane(hem+.055*s,-1)])
   part.v=cut.v;part.w=cut.w;part.f=cut.f
   for j,v in enumerate(part.v):
    if v[2]>hem-.035*s:
     side='l' if v[0]>0 else 'r'
     a=H['thigh_'+side];b=H['calf_'+side]
     d=norm(b-a)
     center=a+d*np.dot(v-a,d)
     if v[2]<H['calf_'+side][2]:
      a=H['calf_'+side];b=H['foot_'+side];d=norm(b-a)
      center=a+d*np.dot(v-a,d)
     amount=float(np.clip((v[2]-(hem-.035*s))/.075,.0,1))
     part.v[j]=center+(v-center)*(1-.48*amount)

 # Hem embroidery / binding.
 trim=accent if cu!='river' else hexrgb('#326e70')
 rows=[]
 for z in [hem,hem+.025*s]:
  row=[]
  for t in np.linspace(0,2*math.pi,nc,endpoint=False):
   p=skirt_point(z,t,.030)
   row.append(p)
  rows.append(row)
 h.grid(rows,trim,0,weights=cw)

 # Collar around neckline.
 nr=[]
 neck_pts=h.v[(hd>.5)&(np.abs(h.v[:,2]-(neck-.005*s))<.025*s)]
 if len(neck_pts):
  ncy=(neck_pts[:,1].min()+neck_pts[:,1].max())/2
  nrx=min(.085*s,max(.052*s,np.max(np.abs(neck_pts[:,0]))+.009*s))
  nry=min(.085*s,max(.048*s,(neck_pts[:,1].max()-neck_pts[:,1].min())/2+.010*s))
 else:ncy=H['neck_01'][1];nrx=.065*s;nry=.06*s
 # Close the actual neckline of the unified tunic toward the base of the neck.
 from collections import Counter, defaultdict
 directed=[]
 edges=Counter()
 for f in top.f:
  ids=f['v']
  for x,y in zip(ids,ids[1:]+ids[:1]):
   edges[tuple(sorted((x,y)))]+=1
 neighbors=defaultdict(list)
 for f in top.f:
  ids=f['v']
  for x,y in zip(ids,ids[1:]+ids[:1]):
   if edges[tuple(sorted((x,y)))]==1:
    directed.append((x,y))
    neighbors[x].append(y);neighbors[y].append(x)
 loops=[];seen=set()
 for start in neighbors:
  if start in seen:continue
  stack=[start];loop=[];seen.add(start)
  while stack:
   x=stack.pop();loop.append(x)
   for y in neighbors[x]:
    if y not in seen:
     seen.add(y);stack.append(y)
  loops.append(loop)
 neckloop=max(loops,key=lambda loop:float(np.mean(top.v[loop,2])))
 neckset=set(neckloop)

 # Fit the neckline to the skin and blend outward into the existing tunic.
 # Measure the neck at the height of the collar.
 section=h.v[(hd>.5)&(np.abs(h.v[:,2]-(neck-.005*s))<.018*s)]
 if len(section)>=8:
  ncy=float((section[:,1].min()+section[:,1].max())/2)
  nrx=min(.085*s,max(.045*s,float(np.max(np.abs(section[:,0])))+.003*s))
  nry=min(.085*s,max(.043*s,float(section[:,1].max()-section[:,1].min())/2+.003*s))

 def collar_point(x,y,dz,extra):
  dx=(x)/nrx;dy=-(y-ncy)/nry
  t=math.atan2(dx,dy)
  st,ct=math.sin(t),math.cos(t)
  return np.array([(nrx+extra)*st,ncy-(nry+extra)*ct,
                   neck+dz*s-.010*s*max(0,ct)])

 # Smooth irregular neckline before attaching the collar strip.
 for _ in range(8):
  avg={}
  for x in neckloop:
   ns=neighbors[x]
   if ns:avg[x]=.5*top.v[x]+.5*np.mean(top.v[ns],axis=0)
  for x,v in avg.items():top.v[x]=v

 collar_weight=rigid(1,{'neck_01':.45,'spine_03':.55})[0]
 vertices=[v.copy() for v in top.v]
 weights=[w.copy() for w in top.w]
 previous={x:x for x in neckloop}
 strip_faces=[]
 for radius_extra,dz,blend in [(.009,-.022,.35),(.001,-.006,.75),(-.003,.003,1.)]:
  current={}
  for x in neckloop:
   src=top.v[x]
   target=collar_point(src[0],src[1],dz,radius_extra*s)
   # Keep the first strip just outside the shoulders.
   current[x]=len(vertices)
   vertices.append(target)
   weights.append(top.w[x]*(1-blend)+collar_weight*blend)
  for x,y in directed:
   if x in neckset and y in neckset:
    ids=[previous[y],previous[x],current[x],current[y]]
    strip_faces.append(dict(v=ids,uv=[[float(vertices[j][0]*4),float(vertices[j][2]*4)] for j in ids],
                            m='Cloth',c=tunic,k=fabric))
  previous=current
 top.v=np.array(vertices)
 top.w=np.array(weights,np.float32)
 top.f.extend(strip_faces)

 nr=[]
 for dz,mult in [(-.012,.0),(.000,.003),(.012,.002),(.016,-.003)]:
  row=[]
  for t in np.linspace(0,2*math.pi,40,endpoint=False):
   x=nrx*math.sin(t);y=ncy-nry*math.cos(t)
   extra=(.007 if dz<0 else (.006 if dz==0 else (.004 if dz<.015 else -.002)))*s
   row.append(collar_point(x,y,dz,extra))
  nr.append(row)
 h.grid(nr,linen,0,weights=rigid(160,{'neck_01':.45,'spine_03':.55}))

 def front(z,x=0,pad=.025):
  # Find front surface using nearby upper-body vertices.
  a=h.v[h.torso_ids]
  sel=a[(np.abs(a[:,2]-z)<.022*s)&(np.abs(a[:,0]-x)<.028*s)]
  if len(sel)<3:
   r=h.section(z)
   xx=np.clip(x/max(r['rx'],.01),-.98,.98)
   return np.array([x,r['cy']-r['ry']*math.sqrt(1-xx*xx)-pad*s,z])
  return np.array([x,float(sel[:,1].min())-pad*s,z])

 # Front placket with small buttons/lacing.
 zz=np.linspace(shoulder-.17*s,neck-.025*s,10)
 pts=[front(z,0,.024) for z in zz]
 h.tube(pts,.004*s,tuple(np.array(tunic)*.65),0,6)
 for k in range(4):
  z=shoulder-.14*s+k*.043*s
  p=front(z,0,.029)
  h.tube([p+np.array([-.018*s,0,0]),p+np.array([.018*s,0,.008*s])],.0028*s,linen,0,5)

 # Belt.
 rows=[]
 for z in [waist-.027*s,waist-.022*s,waist+.022*s,waist+.027*s]:
  rx,ry,cy=torso_ring(z,.041)
  rows.append([np.array([rx*math.sin(t),cy-ry*math.cos(t),z]) for t in np.linspace(0,2*math.pi,40,endpoint=False)])
 bw=lambda v:h.coat_weights(v,hem,neck)
 h.grid(rows,darkleather,2,weights=bw)
 rx,ry,cy=torso_ring(waist,.049)
 buckle=[np.array([x*s,cy-ry-.008*s,waist+z*s]) for x,z in [(-.027,-.026),(.027,-.026),(.027,.026),(-.027,.026)]]
 h.tube(buckle,.0045*s,hexrgb('#a58b55'),4,6,weights=lambda v:rigid(len(v),{'spine_01':1}),closed=True,mat='Cloth')
 # tube count varies; fix weights below centrally.

 # Belt pouch.
 def pouch(angle,group='Body',size=1.,drop=.095):
  z0=waist-drop*s
  rows=[]
  center=skirt_point(z0,angle,.065)
  radial=norm([math.sin(angle),-math.cos(angle),0])
  lateral=np.array([math.cos(angle),math.sin(angle),0])
  for dz,wx,dy in [(-.065,.035,.016),(-.052,.052,.030),(.025,.055,.032),(.055,.047,.022),(.060,.030,.012)]:
   row=[]
   for t in np.linspace(0,2*math.pi,16,endpoint=False):
    row.append(center+lateral*math.sin(t)*wx*s*size+radial*math.cos(t)*dy*s*size+UP*dz*s*size)
   # local orientation: lateral x ? check later
   rows.append(row)
  p=h.grid(rows,leather,2,group=group,weights=lambda v:rigid(len(v),{'pelvis':1}))
  # flap
  fp=[]
  for dz in [-.018,.052]:
   fp.append([center+lateral*x*s*size+radial*(.034*s*size)+UP*dz*s*size for x in np.linspace(-.047,.047,7)])
  q=h.grid(fp,hexrgb('#765238'),2,closed=False,group=group,weights=lambda v:rigid(len(v),{'pelvis':1}))
  return p
 pouch(-1.25)
 if cu=='highland':pouch(0,size=.85,drop=.12)

 # Diagonal leather baldric / clan sash across the chest.
 def chest_surface(z,t,pad=.033):
  p=h.surf(z,t,pad*s)
  return p

 def diagonal(color,fabric,width,group='Body',pad=.034,direction=1):
  # Full loop over one shoulder and under opposite side.
  rows=[]
  # Parameterize a loop: front diagonal from left shoulder to right hip,
  # back diagonal returning to left shoulder.
  path=[]
  low=waist+.035*s;high=shoulder+.065*s
  samples=[]
  # Use front and back in a continuous closed loop.
  N=24
  for j in range(N+1):
   u=j/N
   z=low+(high-low)*u
   t=direction*(-1.30+1.95*u)
   samples.append((z,t))
  for j in range(1,N):
   u=1-j/N
   z=low+(high-low)*u
   # back path from high left to low right
   tt=direction*(.65+(math.pi-.65)*2) 
   # interpolate angles along the back
   start=direction*.65
   end=direction*(-1.30)+direction*2*math.pi
   t=start+(end-start)*(1-u)
   samples.append((z,t))
  for z,t in samples:
   dz=width*s
   row=[chest_surface(min(neck-.015*s,z+dz),t,pad),chest_surface(max(.1,z-dz),t,pad)]
   rows.append(row)
  rows.append(rows[0])
  return h.grid(rows,color,fabric,closed=False,group=group,weights=lambda v:h.coat_weights(v,hem,neck))

 if cu=='highland':
  diagonal(hexrgb('#8b493d') if i%2==0 else hexrgb('#4c6685'),3,.063,pad=.041)
 elif cu=='alpine':
  diagonal(leather,2,.022,pad=.034)
 else:
  diagonal(hexrgb('#76573a'),2,.020,pad=.032)

 # Shoulder mantle / lowered hood for highland and older characters.
 if cu=='highland' or (cu=='alpine' and i in [2,3]):
  rows=[]
  mantle=hexrgb('#4b5148') if cu=='alpine' else (hexrgb('#36485c') if i%2==0 else hexrgb('#5d403a'))
  for j,u in enumerate(np.linspace(1,0,9)):
   row=[]
   for t in np.linspace(.30,2*math.pi-.30,33):
    # u=0 lower edge; u=1 neck
    bottom=shoulder-.13*s+.035*s*math.cos(t)
    lowp=h.surf(min(shoulder-.025*s,bottom+.065*s),t,.035*s)
    lowp[0]*=1.13
    lowp[2]=bottom+.012*s*math.sin(t*5)
    topp=np.array([.083*s*math.sin(t),ncy-.083*s*math.cos(t),neck+.005*s])
    p=lowp*(1-u)+topp*u
    p[2]+=.018*s*math.sin(math.pi*u)
    row.append(p)
   rows.append(row)
  h.grid(rows,mantle,1,closed=False,weights=lambda v: shoulder_weights(h,v))

 # Head measurements.
 hv=h.v[h.w[:,BI['head']]>.65]
 topz=float(h.v[groups['body'],2].max())
 eye=(h.v[groups['joint-l-eye']].mean(0)+h.v[groups['joint-r-eye']].mean(0))/2
 bandz=eye[2]+.065*s
 hs=hv[np.abs(hv[:,2]-bandz)<.025*s]
 hx=max(abs(hs[:,0].min()),abs(hs[:,0].max()))+.023*s
 hy=(hs[:,1].max()-hs[:,1].min())/2+.023*s
 hcy=(hs[:,1].max()+hs[:,1].min())/2
 hw=lambda v:rigid(len(v),{'head':1})

 def head_grid(rows,color,fabric=1,closed=True,group='Body',weights=None,mat='Cloth'):
  return h.grid(rows,color,fabric,closed,weights or hw,group,mat)

 hatcol=hexrgb(pal['hat'])
 headgroup='CivilianHat'
 if cu=='alpine':
  if female and i==3:
   # Linen headscarf covering the back and top of the head.
   hood(h,hexrgb('#c1b49a'),eye,bandz,topz,hx,hy,hcy,headgroup,small=True)
  else:
   # Alpine felt hat with raised brim.
   rows=[]
   ts=np.linspace(0,2*math.pi,40,endpoint=False)
   for mult,dz in [(1.0,.005),(1.25,.002),(1.52,.012),(1.58,.022),(1.50,.022),(1.23,.012),(1,.014)]:
    rows.append([np.array([hx*mult*math.sin(t),hcy-hy*mult*math.cos(t),bandz+dz*s+.012*s*(mult-1)*abs(math.sin(t))*2]) for t in ts])
   # Reverse brim? double sided cloth.
   head_grid(rows,hatcol,1,group=headgroup)
   rows=[]
   for u in np.linspace(0,1,8):
    z=bandz+(.010+.125*u)*s
    mult=1.02 if u<.2 else (1.02-.20*(u-.2)/.8)
    rows.append([np.array([hx*mult*math.sin(t),hcy-hy*mult*math.cos(t),z-(.012*s*u**3*math.cos(t)**2)]) for t in ts])
   rows.append([np.array([hx*.45*math.sin(t),hcy-hy*.45*math.cos(t),bandz+.137*s]) for t in ts])
   rows.append([np.array([.001*math.sin(t),hcy-.001*math.cos(t),bandz+.128*s]) for t in ts])
   head_grid(rows,hatcol,1,group=headgroup)
   rows=[]
   for dz in [.015,.043]:
    rows.append([np.array([hx*1.035*math.sin(t),hcy-hy*1.035*math.cos(t),bandz+dz*s]) for t in ts])
   head_grid(rows,darkleather,2,group=headgroup)
   if not female:
    base=np.array([-hx*1.04,hcy+.015*s,bandz+.035*s])
    rows=[]
    for u in np.linspace(0,1,9):
     center=base+np.array([- .035*u*s,.045*u*s,.15*u*s])
     width=.018*s*math.sin(math.pi*u)**.8+.001*s
     rows.append([center+np.array([0,-width,0]),center+np.array([-.004*s,0,.002*s]),center+np.array([0,width,0])])
    head_grid(rows,hexrgb('#c9bda0'),0,closed=False,group=headgroup)
 elif cu=='highland':
  if i in [0,2]:
   hood(h,hexrgb('#3e4b5c') if i==0 else hexrgb('#555347'),eye,bandz,topz,hx,hy,hcy,headgroup)
  else:
   # Soft wool bonnet.
   rows=[]
   ts=np.linspace(0,2*math.pi,36,endpoint=False)
   for u in np.linspace(0,1,9):
    ang=u*math.pi/2
    r=max(.008,math.cos(ang))
    z=bandz-.005*s+(topz-bandz+.035*s)*math.sin(ang)
    rr=r*(1+.18*math.sin(ang))
    rows.append([np.array([hx*rr*math.sin(t)-.018*s*u,hcy-hy*rr*math.cos(t),z]) for t in ts])
   head_grid(rows,hexrgb('#70443d') if i==1 else hexrgb('#465d58'),3 if i==1 else 1,group=headgroup)
 else:
  if i==0:
   # Woven broad straw sun hat.
   ts=np.linspace(0,2*math.pi,48,endpoint=False)
   rows=[]
   for mult,dz in [(1.85,-.018),(1.87,-.010),(1.45,-.003),(1.0,.008)]:
    rows.append([np.array([hx*mult*math.sin(t),hcy-hy*mult*math.cos(t),bandz+dz*s+.008*s*math.sin(3*t)*(mult-1)]) for t in ts])
   for u in np.linspace(.15,1,7):
    r=max(.008,math.cos(u*math.pi/2)**.65)
    z=bandz+.008*s+(topz-bandz+.025*s)*math.sin(u*math.pi/2)
    rows.append([np.array([hx*r*math.sin(t),hcy-hy*r*math.cos(t),z]) for t in ts])
   head_grid(rows,hatcol,0,group=headgroup)
   head_grid([[np.array([hx*1.025*math.sin(t),hcy-hy*1.025*math.cos(t),bandz+dz*s]) for t in ts] for dz in [.008,.037]],hexrgb('#356e6c'),0,group=headgroup)
  elif female:
   # Wrapped linen scarf.
   hood(h,hexrgb('#d0c4a6') if i==1 else hexrgb('#6e9186'),eye,bandz,topz,hx,hy,hcy,headgroup,small=True)
  else:
   # Wrapped travel headcloth.
   rows=[]
   ts=np.linspace(0,2*math.pi,40,endpoint=False)
   for u in np.linspace(0,1,12):
    ang=u*math.pi/2
    r=max(.008,math.cos(ang)**.8)
    z=bandz-.012*s+(topz-bandz+.043*s)*math.sin(ang)
    for t in ts:pass
    rows.append([np.array([hx*(r+.04)*math.sin(t),hcy-hy*(r+.04)*math.cos(t),z+.006*s*math.sin(2*t+u*12)*math.sin(math.pi*u)]) for t in ts])
   head_grid(rows,hexrgb('#c5b99b'),0,group=headgroup)

 # Eyes, brows and hair.
 eyes=h.fitted('eyes/low-poly','Eyes')
 h.add(eyes)
 brows=h.fitted('eyebrows/'+c['brow'],'Brows')
 h.add(brows)
 hair=h.fitted('hair/'+c['hair'],'Hair')
 # Keep hair primarily attached to the head; long ends can follow upper spine slightly.
 for j,p in enumerate(hair.v):
  if p[2]<neck-.015*s and c['hair'] in ['long01','braid01','ponytail01']:
   u=float(np.clip((neck-.015*s-p[2])/(.18*s),0,1))
   hair.w[j]=rigid(1,{'head':1-.65*u,'spine_03':.65*u})[0]
  else:hair.w[j]=rigid(1,{'head':1})[0]
 haircenter=np.array([0.,hcy,(eye[2]+topz)*.5])
 for j,v in enumerate(hair.v):
  if v[2]>eye[2]-.015*s:
   # Compress the crown hair slightly so hats, hoods and helmets contain it.
   amount=float(np.clip((v[2]-(eye[2]-.015*s))/(.045*s),0,1))
   _,jj,_=h.tree.find(Vector(v))
   bi=groups['body'][jj]
   target=h.v[bi]+h.bn[bi]*.004*s
   hair.v[j]=v*(1-.72*amount)+target*(.72*amount)
  elif c['hair'] in ['long01','bob01','bob02','braid01'] and (cu=='highland' or female):
   _,jj,_=h.tree.find(Vector(v))
   bi=groups['body'][jj]
   target=h.v[bi]+h.bn[bi]*.006*s
   hair.v[j]=v*.65+target*.35
 # Sweep central bangs up onto the forehead so both eyes remain visible.
 for j,v in enumerate(hair.v):
  front_face=v[1]<eye[1]+.025*s
  ax=abs(v[0])/s
  limit=eye[2]+(.030+.002*math.cos(v[0]/max(.001,.06*s)))*s
  if front_face and ax<.074 and v[2]<limit:
   side_w=float(np.clip((.074-ax)/.016,0,1))
   side_w=side_w*side_w*(3-2*side_w)
   lower_w=float(np.clip((v[2]-(eye[2]-.19*s))/(.025*s),0,1))
   wgt=side_w*lower_w
   hair.v[j,2]=v[2]+(limit+(v[2]-limit)*.06-v[2])*wgt
 # Remove any remaining hair polygons crossing the central face.
 clear=[]
 for f in hair.f:
  center=hair.v[f['v']].mean(0)
  if center[1]<eye[1]+.025*s and abs(center[0])<.060*s and eye[2]-.16*s<center[2]<eye[2]+.024*s:
   continue
  clear.append(f)
 hair.f=clear
 # Give longer hair a softer, gently waved fall and let its ends follow the chest.
 if c['hair'] in ['long01','braid01','ponytail01','bob02']:
  for j,v in enumerate(hair.v):
   if v[2]<eye[2]-.055*s:
    u=float(np.clip((eye[2]-.055*s-v[2])/(.16*s),0,1))
    hair.v[j,0]+=.006*s*u*math.sin((eye[2]-v[2])/s*32+i*1.3)
    hair.v[j,1]+=.004*s*u*math.sin((eye[2]-v[2])/s*27+v[0]/s*18)
    if c['hair']!='bob02' and v[2]<neck-.015*s:
     t=float(np.clip((neck-.015*s-v[2])/(.16*s),0,1))
     hair.w[j]=rigid(1,{'head':1-.85*t,'spine_03':.85*t})[0]
 h.add(hair)

 # Builder apron.
 rows=[]
 for j,z in enumerate(np.linspace(knee-.015*s,waist-.025*s,10)):
  row=[]
  for t in np.linspace(-.72,.72,13):
   row.append(skirt_point(z,t,.043+.003*j/9))
  rows.append(row)
 for z in np.linspace(waist,shoulder-.055*s,8)[1:]:
  row=[]
  u=(z-waist)/max(.01,shoulder-.055*s-waist)
  width=.72-.30*u
  for t in np.linspace(-width,width,13):
   row.append(h.surf(z,t,.041*s))
  rows.append(row)
 h.grid(rows,hexrgb('#80603e'),2,closed=False,group='Builder',weights=lambda v:h.coat_weights(v,hem,neck))
 for side in [-1,1]:
  rows=[]
  # Leather straps run from the bib, over the shoulder and down the back.
  path=[]
  for u in np.linspace(0,1,6):
   z=(shoulder-.055*s)*(1-u)+(shoulder+.015*s)*u
   t=side*(.39-.04*u)
   path.append(h.surf(z,t,.046*s))
  cy=H['neck_01'][1]
  for q in np.linspace(0,math.pi,7)[1:-1]:
   x=side*(.105-.025*math.sin(q))*s
   path.append(np.array([x,cy-math.cos(q)*.105*s,shoulder+.015*s+math.sin(q)*.075*s]))
  for u in np.linspace(0,1,6):
   z=(shoulder+.015*s)*(1-u)+(waist+.035*s)*u
   t=math.pi-side*(.38-.12*u)
   path.append(h.surf(z,t,.036*s))
  for j,v in enumerate(path):
   rows.append([v+np.array([-.014*s,0,0]),v+np.array([.014*s,0,0])])
  h.grid(rows,darkleather,2,closed=False,group='Builder',weights=lambda v:shoulder_weights(h,v))

 # Soldier: fitted leather jerkin with stitched panels and shoulder guards.
 armor=h.derived(lambda f:fw(arm,f)<.40 and fw(hd,f)<.6 and np.mean(h.v[f['v'],2])>waist-.05*s,
   .032,hexrgb('#654832'),2,planes=[zplane(waist+.025*s),zplane(neck-.055*s,-1)],smoothing=8,group='Soldier')
 for side in ['l','r']:
  a=H['upperarm_'+side];b=H['lowerarm_'+side];d=norm(b-a)
  for k in range(3):
   start=a+d*(k*.050-.035)*s
   end=a+d*(k*.050+.032)*s
   h.derived(lambda f,side=side:((np.mean(h.v[f['v'],0])>0)==(side=='l')) and fw(arm,f)>.15 and fw(hand,f)<.1,
     .032+k*-.002,hexrgb('#77766c') if cu=='alpine' else leather,4 if cu=='alpine' else 2,
     planes=[(start,d),(end,-d)],smoothing=4,group='Soldier')

 # Soldier helmet, replacing civilian headwear.
 rows=[]
 ts=np.linspace(0,2*math.pi,40,endpoint=False)
 for u in np.linspace(0,1,10):
  ang=u*math.pi/2
  r=max(.006,math.cos(ang)**.85)
  z=bandz-.018*s+(topz-bandz+.052*s)*(math.sin(ang) if cu!='highland' else u**.85)
  rows.append([np.array([hx*1.04*r*math.sin(t),hcy-hy*1.04*r*math.cos(t),z]) for t in ts])
 metal=hexrgb('#85867f') if cu!='river' else hexrgb('#8c7953')
 head_grid(rows,metal,4,group='Soldier')
 head_grid([[np.array([hx*m*math.sin(t),hcy-hy*m*math.cos(t),bandz+dz*s]) for t in ts]
   for m,dz in [(1.22,-.030),(1.23,-.020),(1.04,-.012),(1.045,.012)]],tuple(np.array(metal)*.8),4,group='Soldier')
 # Nasal guard.
 nosebase=np.array([0,eye[1]-.046*s,bandz-.012*s])
 h.tube([nosebase,np.array([0,hcy-hy-.018*s,eye[2]-.025*s])],[.012*s,.008*s],metal,4,6,weights=lambda v:rigid(len(v),{'head':1}),group='Soldier')

 # Player cape: draped from shoulders down the back.
 cape_colors={'alpine':'#8b672f','highland':'#6d3540','river':'#285f65'}
 rows=[]
 bottom=.60*s
 for u in np.linspace(0,1,18):
  row=[]
  z=bottom*(1-u)+(neck-.005*s)*u
  for q in np.linspace(0,1,33):
   spread=1.10+.40*(1-u)
   t=math.pi-spread+2*spread*q
   if u>.78:
    a=(u-.78)/.22
    low=h.surf(shoulder-.015*s,t,.045*s)
    low[0]*=1.12
    high=np.array([.085*s*math.sin(t),ncy-.085*s*math.cos(t),neck-.005*s])
    p=low*(1-a)+high*a
   else:
    refz=max(z,pelvis)
    r=h.section(min(refz,shoulder-.025*s))
    maxrx=max(r['rx'],.19*s)
    # Keep cape behind the body.
    back=max(h.section(float(k))['cy']+h.section(float(k))['ry'] for k in np.linspace(.95*s,1.40*s,10))
    x=(maxrx+.025*s+(1-u)*.12*s)*math.sin(t)
    y=back*.80-.03*s + (-math.cos(t))*(.075*s+.10*s*(1-u))
    fold=(.018*math.sin(q*math.pi*10+.8*u)+.006*math.sin(q*math.pi*17-1.2*u))*s*(1-u)**.8
    sway=.012*s*math.sin(q*math.pi*6+i)*(1-u)**2
    p=np.array([x+.012*s*math.sin(q*math.pi*4)*(1-u),y+fold,z+sway])
   row.append(p)
  rows.append(row)
 # Smooth cape vertically to remove abrupt transitions.
 arr=np.array(rows)
 for _ in range(3):arr[1:-1]=.25*arr[:-2]+.5*arr[1:-1]+.25*arr[2:]
 def cape_w(v):
  out=np.zeros((len(v),len(BONES)),np.float32)
  for j,p in enumerate(v):
   u=float(np.clip((p[2]-bottom)/(neck-bottom),0,1))
   out[j,BI['spine_03']]=.35+.65*u
   out[j,BI['spine_01']]=.65*(1-u)
  return out
 h.grid(arr,hexrgb(cape_colors[cu]),1,closed=False,group='Player',weights=cape_w)
 h.tube(arr[0],.008*s,hexrgb('#b49a5c'),0,6,weights=cape_w,group='Player')
 for edge in [arr[:,0],arr[:,-1]]:
  h.tube(edge,.006*s,hexrgb('#b49a5c'),0,6,weights=cape_w,group='Player')
 # Front clasps.
 for side in [-1,1]:
  p=front(shoulder-.015*s,side*.105*s,.052)
  pts=[p+np.array([.022*s*math.cos(t),0,.022*s*math.sin(t)]) for t in np.linspace(0,2*math.pi,16,endpoint=False)]
  h.tube(pts,.006*s,hexrgb('#b49a5c'),4,6,weights=lambda v:rigid(len(v),{'spine_03':1}),group='Player',closed=True)

 # Repair any mismatched rigid weight arrays (tubes depend on path length).
 for p in h.parts:
  if len(p.w)!=len(p.v):
   raise RuntimeError(f'Weight mismatch {len(p.w)} vs {len(p.v)}')
 return h

def shoulder_weights(h,v):
 out=h.nearest_weights(v)
 for j in range(len(v)):
  moved=out[j,M_ARM].sum()
  out[j,M_ARM]=0
  out[j,BI['spine_03']]+=moved
 return out

def hood(h,color,eye,bandz,topz,hx,hy,hcy,group,small=False):
 s=h.s;rows=[]
 # Open face: rows run from lower back/neck over? 
 # Build a hood as a series of vertical rings around the back and sides,
 # with the opening narrowing toward the forehead.
 levels=14
 if small:
  bottom=h.heads['neck_01'][2]-.015*s
 else:bottom=h.heads['upperarm_l'][2]-.025*s
 for j,u in enumerate(np.linspace(0,1,levels)):
  z=bottom+(topz+.025*s-bottom)*u
  row=[]
  # opening half-angle at front
  if z<eye[2]-.12*s:opening=.65
  elif z<eye[2]+.045*s:opening=.88
  elif z<eye[2]+.105*s:
   opening=.88*(1-(z-(eye[2]+.045*s))/(.060*s))
  else:opening=0
  if z>=eye[2]+.085*s:opening=0.
  opening=max(0.,opening)
  if z<=bandz:
   lower=float(np.clip((bandz-z)/max(.01,bandz-bottom),0,1))
   rx=hx*1.12+(.10 if not small else .005)*s*lower**1.5
   ry=hy*1.12+(.045 if not small else .015)*s*lower
   cy=hcy+(.025 if not small else .005)*s*lower
  else:
   a=float(np.clip((z-bandz)/(topz+.025*s-bandz),0,1))
   r=max(.015,math.cos(a*math.pi/2)**.75)
   rx=hx*1.08*r;ry=hy*1.08*r;cy=hcy
  for t in np.linspace(opening,2*math.pi-opening,33):
   fold=.003*s*math.sin(t*9+u*4)
   row.append(np.array([(rx+fold)*math.sin(t),cy-(ry+fold)*math.cos(t),z]))
  rows.append(row)
 def weights(v):
  out=np.zeros((len(v),len(BONES)),np.float32)
  for j,p in enumerate(v):
   u=float(np.clip((p[2]-(h.heads['neck_01'][2]-.06*s))/.15,0,1))
   out[j,BI['head']]=u;out[j,BI['spine_03']]=1-u
  return out
 h.grid(rows,color,0 if small else 1,closed=False,group=group,weights=weights)
