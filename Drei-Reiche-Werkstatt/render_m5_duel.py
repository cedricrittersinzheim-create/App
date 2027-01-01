import bpy,json,os
from mathutils import Vector
root=os.path.dirname(os.path.abspath(__file__))
meshes=json.load(open(os.path.join(root,'M5-duel-meshes.json')))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*c,1);return m
def rgb(h):
 vals=[int(h[i:i+2],16)/255 for i in (0,2,4)]
 return tuple(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in vals)
verts=[v for m in meshes for v in m['vertices']]
cx=(min(v[0] for v in verts)+max(v[0] for v in verts))/2
cz=(min(v[2] for v in verts)+max(v[2] for v in verts))/2
cy=min(v[1] for v in verts)
for k,m in enumerate(meshes):
 v=[(a-cx,-(c-cz),b-cy) for a,b,c in m['vertices']]
 f=[(j,j+2,j+1) for j in range(0,len(v),3)]
 mesh=bpy.data.meshes.new('Actual Godot duel');mesh.from_pydata(v,[],f);mesh.update()
 obj=bpy.data.objects.new('Actual soldier '+str(k),mesh);bpy.context.collection.objects.link(obj)
 mesh.materials.append(mat(m['color'],rgb(m['color'])))
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,0,-.08));o=bpy.context.object;o.scale=(2.7,2.4,.15);o.data.materials.append(mat('Grass demonstration base',(.18,.28,.12)))
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.world.color=(.35,.35,.35)
bpy.ops.object.light_add(type='AREA',location=(1,-4,8));bpy.context.object.data.energy=900;bpy.context.object.data.size=6
bpy.ops.object.camera_add(location=(3,-4,3.8));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.32))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=3.1;scene.camera=cam
scene.render.resolution_x=1200;scene.render.resolution_y=900;scene.render.resolution_percentage=100
scene.render.filepath=os.path.join(root,'M5-Duell-Modellrender.png')
bpy.ops.render.render(write_still=True)
