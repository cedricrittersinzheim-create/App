"""Render exact exported Godot terrain & tree transforms with test simulation's building/cargo/road state. Not runtime screenshot."""
import bpy, json, math, os, random
from collections import defaultdict
from mathutils import Vector, Matrix
root=os.path.dirname(os.path.abspath(__file__))
roles={'hq':'hq','wood':'wood','quarry':'stone','farm':'farm','sawmill':'wood','smelter':'forge','smith':'forge','armory':'forge','tower':'watchtower','guardhut':'watchtower','fortress':'watchtower','scouttower':'watchtower','bakery':'bakery','brewery':'brewery','sheep':'sheepfold','weaver':'weaver','distillery':'distillery','clay':'clay','irrigation':'irrigation','dairy':'goat','cheese':'cheese'}
def rgb(h):
 vals=[int(h[i:i+2],16)/255 for i in (0,2,4)]
 return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in vals)
def mat(name,c):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*c,1);return m
def meshobj(name,v,f,mat):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update();o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);mesh.materials.append(mat);return o
def cube(pos,size,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos);o=bpy.context.object;o.scale=size;o.data.materials.append(m);return o
def mesh_ground(g):
 m=mat('Vertex-colored meadow',(.25,.36,.15));nodes=m.node_tree.nodes;links=m.node_tree.links;p=nodes.get('Principled BSDF')
 attr=nodes.new('ShaderNodeVertexColor');attr.layer_name='GroundTint'
 tex=nodes.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=5;tex.inputs['Detail'].default_value=2.3
 coord=nodes.new('ShaderNodeTexCoord');links.new(coord.outputs['Object'],tex.inputs['Vector'])
 ramp=nodes.new('ShaderNodeMapRange');ramp.inputs['To Min'].default_value=.79;ramp.inputs['To Max'].default_value=1.13;links.new(tex.outputs['Fac'],ramp.inputs[0])
 mult=nodes.new('ShaderNodeMixRGB');mult.blend_type='MULTIPLY';mult.inputs[0].default_value=1;links.new(attr.outputs['Color'],mult.inputs[1]);links.new(ramp.outputs[0],mult.inputs[2]);links.new(mult.outputs[0],p.inputs['Base Color']);p.inputs['Roughness'].default_value=.96
 v=[(a,-c,b) for a,b,c in g['vertices']];f=[(i,i+2,i+1) for i in range(0,len(v),3)]
 o=meshobj('Actual exported smooth Godot mesh',v,f,m);cols=o.data.color_attributes.new(name='GroundTint',type='FLOAT_COLOR',domain='POINT')
 for a,h in zip(cols.data,g['colors']):a.color=(*rgb(h),1)
 # Weld position duplicates to generate smooth normals; vertex colors retained.
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=.00001);bpy.ops.object.mode_set(mode='OBJECT')
 for face in o.data.polygons:face.use_smooth=True
def mesh_water(g):
 v=[];f=[];m=mat('Water',(.035,.21,.25));nodes=m.node_tree.nodes;p=nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.24;p.inputs['Metallic'].default_value=.08
 tex=nodes.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=9;tex.inputs['Detail'].default_value=2
 bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.12;bump.inputs['Distance'].default_value=.08;m.node_tree.links.new(tex.outputs['Fac'],bump.inputs['Height']);m.node_tree.links.new(bump.outputs['Normal'],p.inputs['Normal'])
 for ax,az,bx,bz,cx,cz,h,color in g['water']:
  i=len(v);v.extend([(ax,-az,h),(bx,-bz,h),(cx,-cz,h)]);f.append((i,i+2,i+1))
 meshobj('Actual exported water footprint',v,f,m)
SQRT3=math.sqrt(3)
def world(p):return (p[0]+p[1]*.5,p[1]*SQRT3*.5)
def axial(x,z):
 r=z*2/SQRT3;q=x-r*.5;t=-q-r
 a,b,c=round(q),round(r),round(t)
 da,db,dc=abs(a-q),abs(b-r),abs(c-t)
 if da>db and da>dc:a=-b-c
 elif db>dc:b=-a-c
 return (a,b)
def smooth_height(ts,x,z):
 p=axial(x,z);v=hex_triangles.get(p)
 if v is None:return 0
 for a,b,c in v:
  den=(b[0]-c[0])*(a[2]-c[2])-(a[0]-c[0])*(b[2]-c[2])
  if abs(den)<1e-10:continue
  u=((b[0]-c[0])*(z-c[2])-(b[2]-c[2])*(x-c[0]))/den
  w=((a[2]-c[2])*(x-c[0])-(a[0]-c[0])*(z-c[2]))/den
  if u>=-1e-5 and w>=-1e-5 and u+w<=1.00001:return a[1]*u+b[1]*w+c[1]*(1-u-w)
 return v[0][2][1]
def tree_batch(g):
 groups=defaultdict(lambda:[[],[]])
 def cylinder(x,y,z,r,h,rt,angle,name,n=8):
  v,f=groups[name];base=len(v)
  v.extend([(x+rad*math.cos(angle+i*2*math.pi/n),y+rad*math.sin(angle+i*2*math.pi/n),z+dz) for dz,rad in [(-h*.5,r),(h*.5,rt)] for i in range(n)])
  f.extend([tuple(base+i for i in reversed(range(n))),tuple(base+i for i in range(n,2*n))]+[(base+i,base+(i+1)%n,base+(i+1)%n+n,base+i+n) for i in range(n)])
 for x,h,z,sc,tint,angle in g['trees']:
  cylinder(x,-z,h+.32*sc,.085*sc,.64*sc,.055*sc,angle,'trunk',7)
  for j in range(3):cylinder(x,-z,h+[.65,.99,1.34][j]*sc,[.38,.29,.19][j]*sc,[.73,.63,.54][j]*sc,(0 if j==2 else .055*sc),angle+j*.6,(tint,j))
 for key,(v,f) in groups.items():
  m=mat('Trunks',rgb('65472f')) if key=='trunk' else mat('Pine-'+str(key),tuple(v+(1-v)*key[1]*.07 for v in rgb(key[0])))
  meshobj(str(key),v,f,m)
import sys
congested='--congested' in sys.argv
for c in ['alpine']:
 suffix='congested' if congested else c
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 d=json.load(open(os.path.join(root,'snapshot-'+suffix+'.json')));ts={tuple(t['p']):t for t in d['tiles']};g=json.load(open(os.path.join(root,'geometry-'+suffix+'.json')))
 hex_triangles={}
 vv=g['vertices']
 for i in range(0,len(vv),3):
  a,b,cc=vv[i:i+3];hex_triangles.setdefault(axial(cc[0],cc[2]),[]).append((a,b,cc))
 def point(p):
  x,z=world(p);return Vector((x,-z,smooth_height(ts,x,z)))
 mesh_ground(g);mesh_water(g)
 # MultiMesh instances exported directly from the native game. Shared mesh per variant.
 convert=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
 for batch in g['nature_batches']:
  vs=[tuple(convert@Vector(v)) for v in batch['vertices']]
  ids=batch['indices'] or list(range(len(vs)))
  fs=[(ids[i],ids[i+2],ids[i+1]) for i in range(0,len(ids),3)]
  mesh=bpy.data.meshes.new(batch['key']);mesh.from_pydata(vs,[],fs);mesh.update()
  m=mat('Nature '+batch['key'],(1.,1.,1.));nodes=m.node_tree.nodes;links=m.node_tree.links;pr=nodes.get('Principled BSDF')
  obj_color=nodes.new('ShaderNodeObjectInfo')
  if batch['vertex_colors']:
   cols=mesh.color_attributes.new(name='NatureVertex',type='FLOAT_COLOR',domain='POINT')
   for a,col in zip(cols.data,batch['vertex_colors']):a.color=(*rgb(col),1)
   attr=nodes.new('ShaderNodeVertexColor');attr.layer_name='NatureVertex'
   mul=nodes.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1
   links.new(attr.outputs['Color'],mul.inputs[1]);links.new(obj_color.outputs['Color'],mul.inputs[2]);links.new(mul.outputs[0],pr.inputs['Base Color'])
  else:links.new(obj_color.outputs['Color'],pr.inputs['Base Color'])
  pr.inputs['Roughness'].default_value=.88
  mesh.materials.append(m)
  for inst in batch['instances']:
   o=bpy.data.objects.new(batch['key'],mesh);bpy.context.collection.objects.link(o)
   basis=Matrix(inst['basis']).transposed();tr=(convert@basis@convert.inverted()).to_4x4();tr.translation=convert@Vector(inst['origin']);o.matrix_world=tr;o.color=(*rgb(inst['color']),1)

 stone=mat('Stone',rgb('8c8269'));roadmat=mat('Road',rgb('c5a16f'));gold=mat('Flag',rgb('e3b94d'));trunk=mat('Post',rgb('513722'));house=mat('Fallback',rgb('b16e3d'));roof=mat('Roof',rgb('5e493e'))
 nd=roadmat.node_tree.nodes;lk=roadmat.node_tree.links;p=nd.get('Principled BSDF');nt=nd.new('ShaderNodeTexNoise');nt.inputs['Scale'].default_value=15;nt.inputs['Detail'].default_value=2;ct=nd.new('ShaderNodeTexCoord');lk.new(ct.outputs['Object'],nt.inputs['Vector']);ramp=nd.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].color=(*rgb('ad8b59'),1);ramp.color_ramp.elements[1].color=(*rgb('d0b181'),1);lk.new(nt.outputs['Fac'],ramp.inputs[0]);lk.new(ramp.outputs[0],p.inputs['Base Color']);p.inputs['Roughness'].default_value=.96
 def patch(a,b,steps):
  low=(min(a[0],b[0]),min(a[1],b[1]));high=(max(a[0],b[0]),max(a[1],b[1]));vv=[];ff=[]
  for i in range(steps+1):
   for j in range(steps+1):
    x=low[0]+(high[0]-low[0])*i/steps;z=low[1]+(high[1]-low[1])*j/steps
    vv.append((x,-z,smooth_height(ts,x,z)+.048))
  for i in range(steps):
   for j in range(steps):
    k=i*(steps+1)+j;ff.append((k,k+steps+1,k+steps+2,k+1))
  obj=meshobj('Conforming dirt road',vv,ff,roadmat);obj.visible_shadow=False
  for face in obj.data.polygons:face.use_smooth=True
 # Exact triangle meshes of dirt, paving and garrison borders exported from Godot.
 paved=mat('Paved stone',rgb('817d6e'))
 n=paved.node_tree.nodes;lk=paved.node_tree.links;pr=n.get('Principled BSDF')
 tex=n.new('ShaderNodeTexBrick');tex.inputs['Scale'].default_value=9;tex.inputs['Mortar Size'].default_value=.035;tex.inputs['Color1'].default_value=(*rgb('8d8877'),1);tex.inputs['Color2'].default_value=(*rgb('68665e'),1)
 coord=n.new('ShaderNodeTexCoord');lk.new(coord.outputs['Object'],tex.inputs['Vector']);lk.new(tex.outputs['Color'],pr.inputs['Base Color'])
 border=mat('Territory',rgb({'alpine':'e7bd60','highland':'c79bda','river':'74d0d5'}[c]))
 nodes=border.node_tree.nodes;pr=nodes.get('Principled BSDF');pr.inputs['Emission Color'].default_value=(*rgb({'alpine':'e7bd60','highland':'c79bda','river':'74d0d5'}[c]),1);pr.inputs['Emission Strength'].default_value=.8
 exact=json.load(open(os.path.join(root,'geometry-roads-'+suffix+'.json')))
 for kind,verts in exact.items():
  v=[(a,-cc,b) for a,b,cc in verts];f=[(i,i+2,i+1) for i in range(0,len(v),3)]
  if v: meshobj(kind,v,f,{'DirtRoads':roadmat,'PavedRoads':paved,'TerritoryBorder':border}[kind])
 actors=json.load(open(os.path.join(root,'actors-'+suffix+'.json')))
 convert=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
 materials={}
 for part in actors:
  if part['kind']=='sphere':bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,radius=.5)
  else:bpy.ops.mesh.primitive_cube_add(size=1)
  o=bpy.context.object
  basis=Matrix(part['basis']).transposed()
  tr=(convert@basis@convert.inverted()).to_4x4()
  tr.translation=convert@Vector(part['origin'])
  o.matrix_world=tr
  col=part['color']
  if col not in materials:materials[col]=mat('Carrier '+col,rgb(col))
  o.data.materials.append(materials[col])
  if part['kind']=='sphere':
   for polygon in o.data.polygons:polygon.use_smooth=True
 for f in d['flags']:
  p=point(f['p']);cube(p+Vector((0,0,.35)),(.065,.065,.7),trunk)

 goods=json.load(open(os.path.join(root,'goods-'+suffix+'.json')))
 mats_goods={}
 for unit in goods:
  color=unit['color']
  if color not in mats_goods:mats_goods[color]=mat('Actual '+unit['res'],rgb(color))
  x,h,z=unit['pos'];cube((x,-z,h),(.115,.115,.10),mats_goods[color])
 for b in d['buildings']:
  def rot(q,r,n):
   for j in range(n%6):q,r=-r,q+r
   return q,r
  pts=[point((b['p'][0]+rot(q,r,b['rot'])[0],b['p'][1]+rot(q,r,b['rot'])[1])) for r in range(b['size'][1]) for q in range(b['size'][0])]
  p=sum(pts,Vector())/len(pts);sy,sx=b['size'][1]*.70,b['size'][0]*.72
  hs=[smooth_height(ts,p.x+i*sx,-p.y+j*sy) for i in [-.5,.5] for j in [-.5,.5]]+[smooth_height(ts,p.x,-p.y)];p.z=max(hs)+.015
  low=min(hs)-.035;cube((p.x,p.y,(p.z+low)/2),(sx,sy,max(.06,p.z-low)),stone)
  if not b['done']:cube(p+Vector((0,0,.07)),(sx,sy,.14),roadmat);continue
  role=roles.get(b['type'],'mine' if b['type'] in ['coal','iron','gold','graniteMine','saltMine','gemMine'] else '')
  detail={'hq':(6.089,4.98),'bakery':(4.986,4.625),'mill':(4.116,3.923),'sawmill':(5.605,4.71)}
  if c=='alpine' and b['type'] in detail:role=b['type']
  glb=os.path.join(root,'assets',c,role+'.glb')
  if role and os.path.exists(glb):
   before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=glb);new=set(bpy.data.objects)-before;pivot=bpy.data.objects.new(b['type'],None);bpy.context.collection.objects.link(pivot)
   for o in new:
    if o.parent not in new:o.parent=pivot
   a,z=sx,sy
   if c=='alpine' and role in detail:
    fit=min(a/detail[role][0],z/detail[role][1]);pivot.scale=(fit,fit,fit)
   else:pivot.scale=(max(.13,a/6),max(.13,z/5),max(.15,min(a,z)/5))
   pivot.rotation_euler[2]=-b['rot']*math.pi/3;pivot.location=p
  else:
   cube(p+Vector((0,0,.4)),(sx,sy,.8),house);bpy.ops.mesh.primitive_cone_add(vertices=7,radius1=max(sx,sy)*.65,radius2=0,depth=.6,location=p+Vector((0,0,1.1)));bpy.context.object.data.materials.append(roof)
 scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.42,.51,.64,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.55
 bpy.ops.object.light_add(type='SUN',location=(0,0,20));sun=bpy.context.object;sun.rotation_euler=(math.radians(25),math.radians(-38),math.radians(-18));sun.data.energy=2.2;sun.data.color=(1,.88,.71);sun.data.angle=.13
 center=point(d['start'])+Vector((-1,1,0));bpy.ops.object.camera_add(location=center+Vector((21,-24,42)));cam=bpy.context.object;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=25;scene.camera=cam
 scene.render.resolution_x=1500;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
 # Static snapshots visualise the exported weather parameters, not a Godot window capture.
 terrain=bpy.data.objects.get('Actual exported smooth Godot mesh')
 ground=terrain.data.materials[0]
 nodes=ground.node_tree.nodes;links=ground.node_tree.links;out=nodes.get('Principled BSDF')
 prev=out.inputs['Base Color'].links[0].from_socket
 cloud_tex=nodes.new('ShaderNodeTexNoise');cloud_tex.inputs['Scale'].default_value=.09;cloud_tex.inputs['Detail'].default_value=1.
 coords=nodes.new('ShaderNodeTexCoord');links.new(coords.outputs['Object'],cloud_tex.inputs['Vector'])
 cloud_ramp=nodes.new('ShaderNodeMapRange');links.new(cloud_tex.outputs['Fac'],cloud_ramp.inputs[0]);cloud_ramp.inputs['From Min'].default_value=.3;cloud_ramp.inputs['From Max'].default_value=.72
 shade=nodes.new('ShaderNodeMixRGB');shade.blend_type='MULTIPLY';shade.inputs[0].default_value=1;links.new(prev,shade.inputs[1]);links.new(cloud_ramp.outputs[0],shade.inputs[2]);links.new(shade.outputs[0],out.inputs['Base Color'])
 atmosphere=[]
 for mode in [0]:
  w=json.load(open(os.path.join(root,'weather-'+suffix+'-'+str(mode)+'.json')))
  for o in atmosphere:bpy.data.objects.remove(o,do_unlink=True)
  atmosphere=[]
  cloud_ramp.inputs['To Min'].default_value=1-w['rain']*.18;cloud_ramp.inputs['To Max'].default_value=1-w['rain']*.18-w['cloud']*.30
  out.inputs['Roughness'].default_value=.96-w['rain']*.30
  paved.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.92-w['rain']*.42
  roadmat.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.96-w['rain']*.46
  sun.data.energy=w['sun_energy']*1.35;sun.data.color=rgb(w['sun_color']);sun.data.angle=.13+w['cloud']*.23
  rotation=w['sun_rotation'];sun.rotation_euler=(math.radians(90+rotation[0]),math.radians(rotation[1]*.8),math.radians(-18))
  scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(*rgb(w['ambient']),1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=w['ambient_energy']
  cloth=mat('Fabric '+str(mode),rgb('487348'))
  for f in d['flags']:
   p=point(f['p']);vv=[];ff=[]
   dx,dy=w['wind'][0],-w['wind'][1];normal=Vector((-dy,dx,0))
   for i in range(13):
    for j in range(4):
     u=i/12;v=j/3;flutter=(math.sin(u*8-w['elapsed']*5.8)+.38*math.sin(u*15-w['elapsed']*8.6))*.055*u*w['strength']
     sag=u*(.045*(1-w['strength'])+.018*math.cos(u*4-w['elapsed']*4.))
     vv.append(tuple(p+Vector((dx*u*.38,dy*u*.38,.57+(v-.5)*.23*(1-u*.44)-sag))+normal*flutter))
   for i in range(12):
    for j in range(3):
     k=i*4+j;ff.append((k,k+4,k+5,k+1))
   atmosphere.append(meshobj('Animated cloth geometry sample',vv,ff,cloth))
  if mode==2:
   rng=random.Random(3017);vv=[];ff=[];rainmat=mat('Rain sample',(.55,.65,.71));rainmat.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.30
   for i in range(420):
    x=center.x+rng.uniform(-13,13);y=center.y+rng.uniform(-13,13);z=rng.uniform(1,8);k=len(vv)
    vv.extend([(x,y,z),(x+.011,y,z),(x+.15,y+.06,z+.33),(x+.139,y+.06,z+.33)]);ff.append((k,k+1,k+2,k+3))
   ob=meshobj('Illustrative rain drops sampled from emission volume',vv,ff,rainmat);ob.visible_shadow=False;atmosphere.append(ob)
  cam.data.ortho_scale=27
  scene.render.resolution_x=1300;scene.render.resolution_y=880;scene.cycles.samples=12
  scene.render.filepath=os.path.join(root,'renders',('M2-Logistik-Stau-Overview' if congested else 'M2-Logistik-'+str(mode))+'.png');bpy.ops.render.render(write_still=True)
  if mode==0 and not congested:
   cam.data.ortho_scale=4.2
   r=next((x for x in d['roads'] if x.get('animal_id',0)>0 and len(x.get('cargo',[]))>1),d['roads'][0]);pp=r['t']*(len(r['path'])-1);j=min(int(pp),len(r['path'])-2);cp=point(r['path'][j]).lerp(point(r['path'][j+1]),pp-j)
   cam.location=cp+Vector((7,-8,8));cam.rotation_euler=(cp+Vector((0,0,.35))-cam.location).to_track_quat('-Z','Y').to_euler()
   scene.render.filepath=os.path.join(root,'renders','M2-Logistik-Arbeiter.png');bpy.ops.render.render(write_still=True)
  print('WEATHER_RENDER_OK',mode,flush=True)
  if mode==0:
   busy=max(d['flags'],key=lambda x:len(x['goods']))
   cp=point(busy['p']);cam.data.ortho_scale=3.0
   cam.location=cp+Vector((5,-5,7));cam.rotation_euler=(cp+Vector((0,0,.15))-cam.location).to_track_quat('-Z','Y').to_euler()
   scene.render.filepath=os.path.join(root,'renders','M2-Logistik-Stau-8-von-8.png' if congested else 'M2-Logistik-Flaggenpuffer.png');bpy.ops.render.render(write_still=True)
