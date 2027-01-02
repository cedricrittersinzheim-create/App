import bpy, bmesh, os, json, gzip, math, sys
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree

BASE='/workspace/human-assets'
D=BASE+'/mpfb2/src/mpfb/data/'
S=BASE+'/system/'
OUT=BASE+'/generated/'

def load_obj(path):
 v=[];uv=[];faces={} ;g='body'
 for line in open(path):
  t=line.split()
  if not t:continue
  if t[0]=='v':v.append([float(a) for a in t[1:4]])
  elif t[0]=='vt':uv.append([float(a) for a in t[1:3]])
  elif t[0]=='g':g=t[1]
  elif t[0]=='f':
   ids=[];ts=[]
   for q in t[1:]:
    a=q.split('/');ids.append(int(a[0])-1)
    ts.append(uv[int(a[1])-1] if len(a)>1 and a[1] else [0.,0.])
   faces.setdefault(g,[]).append((ids,ts))
 return np.array(v,dtype=np.float64),faces

BASEV,BASEF=load_obj(D+'3dobjs/base.obj')
RIG=json.load(open(D+'rigs/standard/rig.game_engine.json'))
BONES=list(RIG)
BI={b:i for i,b in enumerate(BONES)}
ORDER=[]
def visit(b):
 if b in ORDER:return
 p=RIG[b]['parent']
 if p:visit(p)
 ORDER.append(b)
for b in BONES:visit(b)

W=np.zeros((len(BASEV),len(BONES)),np.float32)
for b,ws in json.load(open(D+'rigs/standard/weights.game_engine.json'))['weights'].items():
 for i,w in ws:W[i,BI[b]]=w
# Fill helper vertices later per character where necessary.

groups={}
for g,fs in BASEF.items():
 groups[g]=sorted(set(i for ids,_ in fs for i in ids))

def bmask(prefixes):
 return np.array([any(b==p or b.startswith(p) for p in prefixes) for b in BONES],bool)

M_HAND=bmask(['hand_','index_','middle_','ring_','pinky_','thumb_'])
M_ARM=bmask(['upperarm_','lowerarm_'])|M_HAND
M_LEG=bmask(['thigh_','calf_','foot_','ball_'])
M_FOOT=bmask(['foot_','ball_'])

def cv(a):
 a=np.asarray(a,dtype=float)
 return np.stack([a[...,0],-a[...,2],a[...,1]],axis=-1)

def norm(a):
 a=np.asarray(a,float)
 return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)

def normals(v,faces):
 n=np.zeros_like(v,dtype=float)
 for f in faces:
  ids=f['v']
  for k in range(1,len(ids)-1):
   a,b,c=ids[0],ids[k],ids[k+1]
   fn=np.cross(v[b]-v[a],v[c]-v[a])
   n[a]+=fn;n[b]+=fn;n[c]+=fn
 return norm(n)

def hexrgb(h):
 h=h.lstrip('#')
 return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))

class Part:
 def __init__(self,v,w,faces=None,group='Body'):
  self.v=np.asarray(v,float).copy()
  self.w=np.asarray(w,np.float32).copy()
  self.f=list(faces or [])
  self.group=group
 def copy(self):
  return Part(self.v,self.w,[dict(f) for f in self.f],self.group)

def make_faces(fs,mat,color=(1,1,1),fabric=0):
 return [dict(v=list(ids),uv=[list(t) for t in ts],m=mat,c=color,k=fabric) for ids,ts in fs]

def clip(p,planes):
 """Clip polygons against planes; each plane keeps dot(x-point,normal)>=0."""
 if not planes:return p
 verts=[x.copy() for x in p.v];ws=[x.copy() for x in p.w]
 faces=p.f
 for co,no in planes:
  co=np.asarray(co,float);no=norm(no)
  cache={}
  new=[]
  for f in faces:
   ids=f['v'];ds=[float(np.dot(verts[i]-co,no)) for i in ids]
   if all(d>=-1e-7 for d in ds):
    new.append(f);continue
   if all(d< -1e-7 for d in ds):continue
   oi=[];ou=[]
   for k in range(len(ids)):
    j=(k+1)%len(ids);a=ids[k];b=ids[j];da=ds[k];db=ds[j]
    ina=da>=-1e-7;inb=db>=-1e-7
    if ina:oi.append(a);ou.append(f['uv'][k])
    if ina!=inb:
     key=tuple(sorted((a,b)))
     t=da/(da-db)
     if key not in cache:
      # consistent interpolation independent of direction
      aa,bb=key
      va=verts[aa];vb=verts[bb]
      daa=float(np.dot(va-co,no));dbb=float(np.dot(vb-co,no))
      tt=daa/(daa-dbb)
      cache[key]=len(verts)
      verts.append(va+(vb-va)*tt);ws.append(ws[aa]+(ws[bb]-ws[aa])*tt)
     oi.append(cache[key])
     ua=np.array(f['uv'][k]);ub=np.array(f['uv'][j])
     ou.append((ua+(ub-ua)*t).tolist())
   clean=[];cu=[]
   for i,u in zip(oi,ou):
    if not clean or clean[-1]!=i:clean.append(i);cu.append(u)
   if len(clean)>1 and clean[0]==clean[-1]:clean.pop();cu.pop()
   if len(clean)>=3:new.append(dict(f,v=clean,uv=cu))
  faces=new
 return Part(np.array(verts),np.array(ws),faces,p.group)

def subset(p,fn,mat=None,color=None,fabric=None):
 q=p.copy();q.f=[]
 for f in p.f:
  if fn(f):
   ff=dict(f)
   if mat is not None:ff['m']=mat
   if color is not None:ff['c']=color
   if fabric is not None:ff['k']=fabric
   q.f.append(ff)
 return q

def smooth(p,it=3,factor=.4):
 if not p.f:return
 edges=set()
 for f in p.f:
  ids=f['v']
  for a,b in zip(ids,ids[1:]+ids[:1]):edges.add(tuple(sorted((a,b))))
 e=np.array(list(edges),int)
 count=np.bincount(e.ravel(),minlength=len(p.v))
 # Preserve boundary vertices
 from collections import Counter
 ec=Counter()
 for f in p.f:
  ids=f['v']
  for a,b in zip(ids,ids[1:]+ids[:1]):ec[tuple(sorted((a,b)))]+=1
 boundary=set(i for edge,c in ec.items() if c==1 for i in edge)
 movable=(count>0)
 if boundary:movable[list(boundary)]=False
 for _ in range(it):
  acc=np.zeros_like(p.v)
  np.add.at(acc,e[:,0],p.v[e[:,1]]);np.add.at(acc,e[:,1],p.v[e[:,0]])
  avg=acc/np.maximum(count[:,None],1)
  p.v[movable]+=(avg[movable]-p.v[movable])*factor

def rigid(n,weights):
 w=np.zeros((n,len(BONES)),np.float32)
 for b,x in weights.items():w[:,BI[b]]=x
 return w

class Human:
 def __init__(self,cfg):
  self.cfg=cfg;c=cfg
  v=BASEV.copy()
  age={'young':'young','middleage':'young','old':'old'}[c['age']]
  def add(path,weight):
   if not os.path.exists(path):
    print('MISSING TARGET',path);return
   with gzip.open(path,'rt') as f:
    for l in f:
     if not l.strip() or l[0]=='#':continue
     t=l.split()
     if len(t)>=4:
      v[int(t[0])]+=weight*np.array([float(x) for x in t[1:4]])
  self.add_target=add
  if c['age']=='middleage':
   mixes=[('young',.55),('old',.45)]
  else:mixes=[(age,1.)]
  for ag,wt in mixes:
   add(D+f"targets/macrodetails/{c['eth']}-{c['sex']}-{ag}.target.gz",wt)
   if c['sex']=='male':
    add(D+f"targets/macrodetails/universal-male-{ag}-maxmuscle-averageweight.target.gz",.22*wt)
   if c['index']==1 or c['index']==2:
    add(D+f"targets/macrodetails/universal-{c['sex']}-{ag}-averagemuscle-maxweight.target.gz",(.12+.08*c['index'])*wt)
  i=c['index']
  faces=[
   [('head/head-rectangular',.35),('nose/nose-hump-incr',.4),('chin/chin-width-incr',.3)],
   [('head/head-oval',.4),('nose/nose-scale-horiz-decr',.25),('mouth/mouth-angles-up',.15)],
   [('head/head-round',.35),('nose/nose-scale-horiz-incr',.4),('chin/chin-prominent-incr',.25)],
   [('head/head-diamond',.4),('nose/nose-curve-convex',.3),('chin/chin-height-incr',.2)]
  ][i]
  for path,wt in faces:add(D+'targets/'+path+'.target.gz',wt)
  self.raw=v
  body=groups['body']
  lo=v[body,1].min();hi=v[body,1].max()
  self.scale=c['height']/(hi-lo)
  self.lo=lo
  self.v=self.transform(v)
  self.h=c['height'];self.s=self.h/1.8
  self.heads={};self.tails={}
  for b in BONES:
   for key,dest in [('head',self.heads),('tail',self.tails)]:
    info=RIG[b][key]
    if info.get('cube_name') in groups and groups[info['cube_name']]:
     dest[b]=self.v[groups[info['cube_name']]].mean(0)
    elif info.get('vertex_indices'):
     dest[b]=self.v[info['vertex_indices']].mean(0)
    else:dest[b]=np.array(info['default_position'],float)
  self.heads['Root']=np.zeros(3);self.tails['Root']=np.array([0.,0.,.1])
  for b in BONES:
   if np.linalg.norm(self.tails[b]-self.heads[b])<.002:
    self.tails[b]=self.heads[b]+np.array([0,0,.025])
  self.w=W.copy()
  missing=self.w.sum(1)<.001
  # Transfer weights to unweighted helper vertices from nearest body vertex.
  self.tree=KDTree(len(body))
  for j,idx in enumerate(body):self.tree.insert(self.v[idx],j)
  self.tree.balance()
  for idx in np.where(missing)[0]:
   _,j,_=self.tree.find(self.v[idx]);self.w[idx]=W[body[j]]
  self.body=Part(self.v,self.w,make_faces(BASEF['body'],'Skin'))
  self.bn=normals(self.v,self.body.f)
  self.parts=[]
  self.torso_ids=np.array([j for j in body if self.w[j,M_ARM].sum()<.25 and self.w[j,BI['head']]<.4])
  self.sections={}

 def transform(self,v):
  a=np.asarray(v,float).copy()
  a[...,1]-=self.lo
  return cv(a)*self.scale

 def nearest_weights(self,pts):
  body=groups['body'];out=[]
  for p in pts:
   ns=self.tree.find_n(Vector(p),3)
   ww=np.zeros(len(BONES),np.float32);total=0
   for _,j,d in ns:
    a=1/(d+.008)**2;ww+=self.w[body[j]]*a;total+=a
   out.append(ww/total)
  return np.array(out,np.float32)

 def fitted(self,folder,mat,group='Body'):
  folder=S+folder
  mc=[f for f in os.listdir(folder) if f.endswith('.mhclo')][0]
  path=os.path.join(folder,mc)
  meta={};rows=[];mode=False
  for l in open(path):
   t=l.split()
   if not t or t[0]=='#':continue
   if t[0]=='verts':mode=True;continue
   if t[0]=='delete_verts':mode=False;continue
   numeric=t[0].lstrip('-').isdigit()
   if mode and numeric and len(t) in (1,9):
    rows.append(t)
   elif not numeric:meta[t[0]]=t[1:]
  scale=np.ones(3)
  for axis,key in enumerate(['x_scale','y_scale','z_scale']):
   if key in meta:
    a,b,den=meta[key];scale[axis]=abs(self.raw[int(a),axis]-self.raw[int(b),axis])/float(den)
  pts=[];ws=[]
  for t in rows:
   if len(t)==1:
    idx=int(t[0]);pts.append(self.raw[idx]);ws.append(self.w[idx])
   else:
    ids=np.array([int(x) for x in t[:3]]);ww=np.array([float(x) for x in t[3:6]])
    pts.append((self.raw[ids]*ww[:,None]).sum(0)+np.array([float(x) for x in t[6:9]])*scale)
    ws.append((self.w[ids]*ww[:,None]).sum(0))
  obj,fs=load_obj(os.path.join(folder,meta['obj_file'][0]))
  allf=[f for arr in fs.values() for f in arr]
  p=Part(self.transform(np.array(pts)),np.array(ws),make_faces(allf,mat),group)
  return p

 def add(self,p):
  self.parts.append(p);return p

 def section(self,z):
  key=round(float(z),3)
  if key in self.sections:return self.sections[key]
  ids=self.torso_ids
  a=self.v[ids]
  sel=a[np.abs(a[:,2]-z)<.035*self.s]
  if len(sel)<8:
   order=np.argsort(np.abs(a[:,2]-z))[:30];sel=a[order]
  xmin,xmax=sel[:,0].min(),sel[:,0].max()
  ymin,ymax=sel[:,1].min(),sel[:,1].max()
  r=dict(rx=max(abs(xmin),abs(xmax)),cy=(ymin+ymax)/2,ry=(ymax-ymin)/2)
  self.sections[key]=r
  return r

 def surf(self,z,theta,pad=0,flare=0):
  r=self.section(z)
  rx=r['rx']+pad+flare;ry=r['ry']+pad+flare*.8
  return np.array([rx*math.sin(theta),r['cy']-ry*math.cos(theta),z])

 def grid(self,rows,color,fabric=1,closed=True,weights=None,group='Body',mat='Cloth',uvscale=None):
  a=np.asarray(rows,float);nr,nc=a.shape[:2]
  v=a.reshape(-1,3)
  fs=[]
  # Cumulative distances for stable fabric UVs.
  vv=np.zeros(nr)
  for j in range(1,nr):vv[j]=vv[j-1]+np.mean(np.linalg.norm(a[j]-a[j-1],axis=1))
  uu=np.zeros((nr,nc+1))
  for j in range(nr):
   for i in range(nc if closed else nc-1):
    uu[j,i+1]=uu[j,i]+np.linalg.norm(a[j,(i+1)%nc]-a[j,i])
  tile=np.mean([uu[:,nc if closed else nc-1].mean()])
  for j in range(nr-1):
   for i in range(nc if closed else nc-1):
    k=(i+1)%nc
    ids=[j*nc+i,j*nc+k,(j+1)*nc+k,(j+1)*nc+i]
    uv=[[uu[j,i]*4,vv[j]*4],[uu[j,i+1]*4,vv[j]*4],[uu[j+1,i+1]*4,vv[j+1]*4],[uu[j+1,i]*4,vv[j+1]*4]]
    fs.append(dict(v=ids,uv=uv,m=mat,c=color,k=fabric))
  w=self.nearest_weights(v) if weights is None else (weights(v) if callable(weights) else weights)
  return self.add(Part(v,w,fs,group))

 def tube(self,points,radii,color,fabric=2,sides=8,weights=None,group='Body',mat='Cloth',closed=False):
  pts=np.asarray(points,float)
  rows=[]
  if np.isscalar(radii):radii=[radii]*len(pts)
  for j,p in enumerate(pts):
   if closed:t=pts[(j+1)%len(pts)]-pts[(j-1)%len(pts)]
   else:t=pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]
   t=norm(t)
   ref=np.array([0.,0.,1.]) if abs(t[2])<.9 else np.array([1.,0.,0.])
   u=norm(np.cross(t,ref));q=np.cross(t,u)
   rows.append([p+radii[j]*(math.cos(k*2*math.pi/sides)*u+math.sin(k*2*math.pi/sides)*q) for k in range(sides)])
  if closed:rows.append(rows[0])
  # Orientation: u x q = t. increasing angle ... 
  p=self.grid(rows,color,fabric,True,weights,group,mat)
  return p

 def coat_weights(self,v,hem,top):
  out=np.zeros((len(v),len(BONES)),np.float32)
  pelvis=self.heads['pelvis'][2]
  for j,p in enumerate(v):
   z=p[2]
   if z>=pelvis:
    _,idx,_=self.tree.find(Vector(p))
    src=groups['body'][idx]
    ww=self.w[src].copy()
    ww[M_ARM|M_LEG]=0
    if ww.sum()<.01:ww[BI['pelvis']]=1
    out[j]=ww/ww.sum()
   else:
    t=np.clip((pelvis-z)/max(.1,pelvis-hem),0,1)
    side=np.clip(.5+p[0]/(.20*self.s),0,1)
    # smooth transition between legs
    side=side*side*(3-2*side)
    leg=.18+.57*t
    out[j,BI['pelvis']]=1-leg
    out[j,BI['thigh_l']]=leg*side
    out[j,BI['thigh_r']]=leg*(1-side)
  return out

 def derived(self,fn,offset,color,fabric=1,planes=(),smoothing=3,group='Body',mat='Cloth',arm_planes=()):
  p=subset(self.body,fn,mat,color,fabric)
  smooth(p,smoothing,.45)
  n=normals(p.v,p.f)
  # Use original normals to retain outward direction.
  n=self.bn.copy()
  folds=.0025*np.sin(p.v[:,2]*91+p.v[:,0]*35)+.002*np.sin(p.v[:,2]*53-p.v[:,1]*60)
  p.v=self.v+n*(offset*self.s+folds[:,None]*min(1,offset/.01))
  # The smoothing above should relax the offset garment too.
  smooth(p,2,.25)
  p=clip(p,list(planes))
  if arm_planes:
   for sign,plane in arm_planes:
    arm_faces=[];body_faces=[]
    for f in p.f:
     center=p.v[f['v']].mean(0)
     weight=p.w[f['v']].mean(0)[M_ARM].sum()
     (arm_faces if center[0]*sign>0 and weight>.20 else body_faces).append(f)
    arms=Part(p.v,p.w,arm_faces,p.group)
    cut=clip(arms,[plane])
    p=Part(cut.v,cut.w,body_faces+cut.f,p.group)
  p.group=group
  # Project clothing UVs cyclically by dominant region; assign per face to avoid seams.
  for f in p.f:
   ids=f['v'];center=p.v[ids].mean(0)
   ws=p.w[ids].mean(0)
   dominant=BONES[int(np.argmax(ws))]
   if dominant.startswith(('upperarm','lowerarm','hand','thigh','calf','foot','clavicle')):
    side='l' if center[0]>0 else 'r'
    if dominant.startswith(('upperarm','lowerarm','hand','clavicle')):
     a=self.heads['upperarm_'+side];b=self.heads['hand_'+side]
    else:
     a=self.heads['thigh_'+side];b=self.heads['foot_'+side]
    axis=norm(b-a)
    u=norm(np.cross(axis,[0,1,0]));q=np.cross(axis,u)
    rel=p.v[ids]-a
    ang=np.arctan2(rel@q,rel@u)
    along=rel@axis
    radius=.065*self.s
   else:
    ang=np.arctan2(p.v[ids,0],-p.v[ids,1])
    along=p.v[ids,2];radius=.16*self.s
   ref=math.atan2(np.sin(ang).mean(),np.cos(ang).mean())
   ang=ref+(ang-ref+np.pi)%(2*np.pi)-np.pi
   f['uv']=[[float(aa*radius*4),float(bb*4)] for aa,bb in zip(ang,along)]
  return self.add(p)
