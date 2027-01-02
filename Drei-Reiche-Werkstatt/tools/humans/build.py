import sys, os
sys.path.insert(0,'/workspace/human-assets')
from clothing import *
import time, pickle

def setup_source():
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=BASE+'/ual/glTF/AnimationLibrary_Godot_Standard.gltf')
 src=next(o for o in bpy.data.objects if o.type=='ARMATURE')
 acts={a.name.replace('_Rig',''):a for a in bpy.data.actions}
 mapping={'pelvis':'DEF-hips','spine_01':'DEF-spine.001','spine_02':'DEF-spine.002','spine_03':'DEF-spine.003','neck_01':'DEF-neck','head':'DEF-head'}
 for side,S0 in [('l','L'),('r','R')]:
  for a,b in [('clavicle','shoulder'),('upperarm','upper_arm'),('lowerarm','forearm'),('hand','hand'),('thigh','thigh'),('calf','shin'),('foot','foot'),('ball','toe')]:
   mapping[a+'_'+side]=f'DEF-{b}.{S0}'
  for k in range(1,4):
   for a,b in [('index','f_index'),('middle','f_middle'),('ring','f_ring'),('pinky','f_pinky'),('thumb','thumb')]:
    mapping[f'{a}_{k:02d}_{side}']=f'DEF-{b}.{k:02d}.{S0}'
 clips={
 'idle':('Idle_Loop',24),'walk':('Walk_Loop',24),'run':('Jog_Fwd_Loop',22),
 'carry':('Walk_Loop',24),'carry_idle':('Idle_Loop',24),
 'chop':('Idle_Loop',24),'hammer':('Idle_Loop',24),
 'soldier_idle':('Sword_Idle',24),'attack':('Sword_Attack',30)}
 data={}
 scene=bpy.context.scene
 if src.animation_data is None:src.animation_data_create()
 for tr in src.animation_data.nla_tracks:tr.mute=True
 for name,(an,count) in clips.items():
  act=acts[an];src.animation_data.action=act
  if hasattr(src.animation_data,'action_slot') and len(act.slots):
   src.animation_data.action_slot=act.slots[0]
  start,end=act.frame_range
  duration=(end-start)/scene.render.fps
  if name in ['chop','hammer']:duration=1.2 if name=='chop' else .9
  frames=[]
  for j in range(count+1):
   u=j/count
   fr=start+(end-start)*u
   scene.frame_set(int(math.floor(fr)),subframe=fr-math.floor(fr))
   bpy.context.view_layer.update()
   poses={}
   for b,sb in mapping.items():
    pb=src.pose.bones[sb]
    rest=(src.matrix_world@src.data.bones[sb].matrix_local).to_quaternion()
    now=(src.matrix_world@pb.matrix).to_quaternion()
    delta=now@rest.inverted()
    poses[b]=delta
   hip=src.matrix_world@src.pose.bones['DEF-hips'].head
   resthip=src.matrix_world@src.data.bones['DEF-hips'].head_local
   frames.append(dict(delta=poses,hip=hip-resthip))
  data[name]=dict(frames=frames,duration=duration)
 rest={}
 for b,sb in mapping.items():
  bone=src.data.bones[sb]
  rest[b]=dict(head=src.matrix_world@bone.head_local,tail=src.matrix_world@bone.tail_local)
 # Use child positions for consistent limb directions.
 children={'upperarm_l':'lowerarm_l','lowerarm_l':'hand_l','hand_l':'middle_01_l','thigh_l':'calf_l','calf_l':'foot_l','foot_l':'ball_l',
 'upperarm_r':'lowerarm_r','lowerarm_r':'hand_r','hand_r':'middle_01_r','thigh_r':'calf_r','calf_r':'foot_r','foot_r':'ball_r'}
 for b,ch in children.items():rest[b]['tail']=rest[ch]['head'].copy()
 # Use a more relaxed stance for soldiers waiting, while retaining the armed upper body.
 idle=data['idle']['frames']
 for j,fr in enumerate(data['soldier_idle']['frames']):
  base=idle[min(j,len(idle)-1)]
  for b in ['pelvis','spine_01','spine_02','spine_03','neck_01','head',
            'thigh_l','thigh_r','calf_l','calf_r','foot_l','foot_r','ball_l','ball_r']:
   fr['delta'][b]=base['delta'][b].slerp(fr['delta'][b],.20)
  fr['hip']=base['hip'].copy()
 bpy.ops.wm.read_factory_settings(use_empty=True)
 return data,rest

def create_armature(h):
 arm=bpy.data.armatures.new('HumanSkeleton')
 obj=bpy.data.objects.new('Human',arm)
 bpy.context.collection.objects.link(obj)
 bpy.context.view_layer.objects.active=obj
 obj.select_set(True)
 bpy.ops.object.mode_set(mode='EDIT')
 for b in ORDER:
  eb=arm.edit_bones.new(b)
  eb.head=Vector(h.heads[b]);eb.tail=Vector(h.tails[b])
  eb.roll=float(RIG[b].get('roll',0))
  if RIG[b]['parent']:eb.parent=arm.edit_bones[RIG[b]['parent']]
 bpy.ops.object.mode_set(mode='OBJECT')
 return obj

MATS={}
def get_mat(name):
 if name in bpy.data.materials:return bpy.data.materials[name]
 m=bpy.data.materials.new(name);m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF')
 bs.inputs['Roughness'].default_value=.85 if name=='Cloth' else .58
 m.diffuse_color=(.6,.5,.4,1)
 return m

def srgb_to_linear(c):
 return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4

def build_mesh(h,arm,group,lod):
 parts=[p for p in h.parts if p.group==group and p.f]
 if not parts:return None
 vs=[];weights=[];faces=[];mats=[]
 offset=0
 for p in parts:
  used=sorted(set(i for f in p.f for i in f['v']))
  mp={old:offset+j for j,old in enumerate(used)}
  vs.extend(p.v[used].tolist());weights.extend(p.w[used].tolist())
  for f in p.f:
   if lod==2 and f['m']=='Brows':continue
   if f['m'] not in mats:mats.append(f['m'])
   faces.append(([mp[i] for i in f['v']],f))
  offset+=len(used)
 name=f'{group}_LOD{lod}'
 me=bpy.data.meshes.new(name)
 me.from_pydata(vs,[],[ids for ids,f in faces])
 me.update()
 for m in mats:me.materials.append(get_mat(m))
 me.uv_layers.new(name='UVMap')
 me.uv_layers.new(name='Fabric')
 me.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
 uvdata=[];fabric=[];colors=[];mids=[]
 for ids,f in faces:
  uvdata.extend(f['uv'])
  fabric.extend([(float(f['k'])/4.,.5)]*len(ids))
  rgba=[srgb_to_linear(float(x)) for x in f['c']]+[1.]
  colors.extend([rgba]*len(ids))
  mids.append(mats.index(f['m']))
 assert len(uvdata)==len(me.loops)
 me.polygons.foreach_set('material_index',np.asarray(mids,np.int32))
 me.polygons.foreach_set('use_smooth',np.ones(len(faces),bool))
 me.uv_layers['UVMap'].data.foreach_set('uv',np.asarray(uvdata,np.float32).ravel())
 me.uv_layers['Fabric'].data.foreach_set('uv',np.asarray(fabric,np.float32).ravel())
 me.color_attributes['Color'].data.foreach_set('color',np.asarray(colors,np.float32).ravel())
 me.uv_layers.active=me.uv_layers['UVMap']
 me.uv_layers['UVMap'].active_render=True
 me.color_attributes.active_color=me.color_attributes['Color']
 obj=bpy.data.objects.new(name,me)
 bpy.context.collection.objects.link(obj)
 obj.parent=arm
 vg=[obj.vertex_groups.new(name=b) for b in BONES]
 wa=np.asarray(weights,np.float32)
 wa=np.maximum(wa,0)
 if wa.shape[1]>4:
  idx=np.argpartition(wa,-4,axis=1)[:,:-4]
  np.put_along_axis(wa,idx,0,axis=1)
 sums=wa.sum(1)
 wa[sums<.00001,BI['pelvis']]=1
 wa/=np.maximum(wa.sum(1)[:,None],1e-8)
 for bi in range(len(BONES)):
  for vi in np.nonzero(wa[:,bi]>.0001)[0]:
   vg[bi].add([int(vi)],float(wa[vi,bi]),'REPLACE')
 bpy.context.view_layer.objects.active=obj
 for o in bpy.context.selected_objects:o.select_set(False)
 obj.select_set(True)
 ratio=[.39,.155,.041][lod]
 if group!='Body':ratio=[.55,.23,.08][lod]
 mod=obj.modifiers.new('Reduce','DECIMATE')
 mod.ratio=ratio
 mod.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=mod.name)
 mod=obj.modifiers.new('Armature','ARMATURE');mod.object=arm
 return obj

def aim(direction):
 return Vector(direction).normalized()

def animate(h,arm,data,rest):
 scene=bpy.context.scene
 scene.render.fps=24
 arm.animation_data_create()
 restq={b:arm.data.bones[b].matrix_local.to_quaternion() for b in BONES}
 align={}
 for b in BONES:
  align[b]=Quaternion()
  if b in rest and any(b.startswith(k) for k in ['upperarm','lowerarm','hand_','thigh','calf','foot','index','middle','ring','pinky','thumb','ball']):
   td=Vector(h.tails[b]-h.heads[b]).normalized()
   # Head to child gives a better direction.
   child=None
   for a,c in [('upperarm_','lowerarm_'),('lowerarm_','hand_'),('hand_','middle_01_'),('thigh_','calf_'),('calf_','foot_'),('foot_','ball_')]:
    if b.startswith(a):child=c+b[-1]
   if child:td=Vector(h.heads[child]-h.heads[b]).normalized()
   sd=(rest[b]['tail']-rest[b]['head']).normalized()
   align[b]=td.rotation_difference(sd)

 for name,clipdata in data.items():
  action=bpy.data.actions.new(name)
  action.use_fake_user=True
  arm.animation_data.action=action
  previous={}
  count=len(clipdata['frames'])-1
  for j,fr in enumerate(clipdata['frames']):
   u=j/count
   frame=u*clipdata['duration']*24
   desired={}
   positions={}
   # Authored arm directions for carrying and tool work.
   overrides={}
   if name in ['carry','carry_idle','chop','hammer']:
    for side,sgn in [('l',1),('r',-1)]:
     if name.startswith('carry'):
      bob=.025*math.sin(u*4*math.pi)
      up=(sgn*.16,-.30,-.94)
      low=(-sgn*.30,-.94,.12+bob)
      hand=(-sgn*.20,-.98,0)
     elif name=='chop':
      # Slow lift followed by a fast downward strike and recovery.
      if u<.62:a=u/.62;a=a*a*(3-2*a)
      elif u<.76:a=1-(u-.62)/.14
      else:a=0
      up=(sgn*.22,-.30-.35*a,-.91+1.65*a)
      low=(-sgn*.22,-.80-.15*a,-.05+1.05*a)
      hand=(-sgn*.12,-.8,-.15+.8*a)
     else:
      if u<.60:a=u/.60;a=a*a*(3-2*a)
      elif u<.75:a=1-(u-.60)/.15
      else:a=0
      if side=='r':
       up=(-.18,-.15-.25*a,-.96)
       low=(.10,-.88,-.30+.95*a)
       hand=(.05,-.9,-.35+.9*a)
      else:
       up=(.15,-.25,-.95)
       low=(-.15,-.85,-.35)
       hand=(-.10,-.95,-.20)
     overrides['upperarm_'+side]=(up,'lowerarm_'+side)
     overrides['lowerarm_'+side]=(low,'hand_'+side)
     overrides['hand_'+side]=(hand,'middle_01_'+side)

   for b in ORDER:
    parent=RIG[b]['parent']
    if parent:
     localrest=restq[parent].inverted()@restq[b]
     inherited=desired[parent]@localrest
     bone=arm.data.bones[b]
     offset=arm.data.bones[parent].matrix_local.inverted()@bone.head_local
     positions[b]=positions[parent]+desired[parent]@offset
    else:
     inherited=restq[b].copy()
     positions[b]=Vector(h.heads[b])
    if b in fr['delta']:
     delta=fr['delta'][b].copy()
     q=delta@align[b]@restq[b]
    else:q=inherited.copy()
    if b=='pelvis':
     delta_h=fr['hip']* (h.heads['pelvis'][2]/rest['pelvis']['head'].z)
     positions[b]=Vector(h.heads[b])+Vector((0,0,delta_h.z))
    if name in ['chop','hammer'] and b in ['spine_02','spine_03']:
     if u<.62:a=u/.62
     elif u<.76:a=1-(u-.62)/.14
     else:a=0
     lean=(.16 if name=='chop' else .10)*(1-a)-(.04*a)
     q=Quaternion((1,0,0),lean*.5)@q
    if b in overrides:
     direction,ch=overrides[b]
     local=Vector(h.heads[ch]-h.heads[b])
     # Desired direction is absolute; calculate orientation from rest.
     current=Vector(local).normalized()
     q=current.rotation_difference(Vector(direction).normalized())@restq[b]
    if (name.startswith('carry') or name in ['chop','hammer']) and any(b.startswith(k) for k in ['index','middle','ring','pinky','thumb']):
     # Gently curl fingers relative to the hand.
     side=b[-1];sgn=1 if side=='l' else -1
     angle=.30 if name.startswith('carry') else .65
     if b.startswith('thumb'):angle*=.35
     axis=restq[b].inverted()@Vector((0,0,1))
     q=inherited@Quaternion((1,0,0),angle)
    desired[b]=q
    basis=inherited.inverted()@q
    basis.normalize()
    if b in previous and previous[b].dot(basis)<0:basis.negate()
    previous[b]=basis.copy()
    pb=arm.pose.bones[b]
    pb.rotation_mode='QUATERNION'
    pb.rotation_quaternion=basis
    pb.keyframe_insert('rotation_quaternion',frame=frame,group=b)
    if b=='pelvis':
     parent=RIG[b]['parent']
     delta_pos=positions[b]-Vector(h.heads[b])
     pb.location=restq[b].inverted()@delta_pos
     pb.keyframe_insert('location',frame=frame,group=b)
  action.frame_range=(0,clipdata['duration']*24)
  track=arm.animation_data.nla_tracks.new()
  track.name=name
  track.strips.new(name,0,action)
  track.mute=True
  arm.animation_data.action=None
 for pb in arm.pose.bones:
  pb.rotation_quaternion=Quaternion();pb.location=(0,0,0)

def main():
 args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
 configs=json.load(open(OUT+'variants.json'))
 selected=[c for c in configs if not args or c['key'] in args or c['culture'] in args]
 data,rest=setup_source()
 for c in selected:
  t=time.time()
  bpy.ops.wm.read_factory_settings(use_empty=True)
  h=Human(c);dress(h)
  arm=create_armature(h)
  objects=[]
  for group in ['Body','CivilianHat','Builder','Soldier','Player']:
   for lod in range(3):
    o=build_mesh(h,arm,group,lod)
    if o:objects.append(o)
  animate(h,arm,data,rest)
  for o in bpy.context.selected_objects:o.select_set(False)
  arm.select_set(True)
  for o in objects:o.select_set(True)
  bpy.context.view_layer.objects.active=arm
  path=OUT+c['key']+'.glb'
  bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,
    export_animations=True,export_animation_mode='ACTIONS',export_nla_strips=False,
    export_force_sampling=True,export_frame_range=False,
    export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_yup=True,export_skins=True,
    export_all_influences=False,export_def_bones=False,
    export_optimize_animation_size=True)
  stats={o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in objects}
  json.dump(dict(config=c,triangles=stats),open(OUT+c['key']+'.json','w'),indent=2)
  print('BUILT',c['key'],round(time.time()-t,2),'seconds',os.path.getsize(path),'bytes',stats,flush=True)

if __name__=='__main__':main()
