import bpy,json,os
from mathutils import Vector
root=os.path.dirname(os.path.abspath(__file__))
stages=json.load(open(os.path.join(root,'M7-wood-actual-meshes.json')))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*c,1);return m
def rgb(h):
 vals=[int(h[i:i+2],16)/255 for i in (0,2,4)]
 return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in vals)
green=mat('Demonstration plate',(.19,.30,.13));ink=mat('Label',(.07,.10,.06))
labels={'outbound':'1  Zum Baum','work':'2  Fällen','return':'3  Zwei Holz zurück'}
for i,stage in enumerate(stages):
 vertices=[v for m in stage['meshes'] for v in m['vertices']]
 cx=(min(v[0] for v in vertices)+max(v[0] for v in vertices))/2
 cz=(min(v[2] for v in vertices)+max(v[2] for v in vertices))/2
 cy=min(v[1] for v in vertices)
 x=i*4.6
 for k,m in enumerate(stage['meshes']):
  v=[(a-cx+x,-(c-cz),b-cy) for a,b,c in m['vertices']]
  f=[(j,j+2,j+1) for j in range(0,len(v),3)]
  mesh=bpy.data.meshes.new('Exported native mesh');mesh.from_pydata(v,[],f);mesh.update()
  obj=bpy.data.objects.new(stage['phase']+' '+str(k),mesh);bpy.context.collection.objects.link(obj)
  mesh.materials.append(mat(m['color'],rgb(m['color'])))
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,0,-.10));o=bpy.context.object;o.scale=(4.3,4,.16);o.data.materials.append(green)
 bpy.ops.object.text_add(location=(x,-1.7,-.015));o=bpy.context.object;o.data.body=labels[stage['phase']];o.data.align_x='CENTER';o.data.size=.30;o.data.materials.append(ink)
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.world.color=(.35,.35,.35)
bpy.ops.object.light_add(type='AREA',location=(4,-4,9));bpy.context.object.data.energy=1200;bpy.context.object.data.size=8
bpy.ops.object.camera_add(location=(6,-8,12));cam=bpy.context.object;cam.rotation_euler=(Vector((4.6,0,.2))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=15.4;scene.camera=cam
scene.render.resolution_x=1700;scene.render.resolution_y=900;scene.render.resolution_percentage=100
scene.render.filepath=os.path.join(root,'M7-Holzfaeller-Modellrender.png')
bpy.ops.render.render(write_still=True)
