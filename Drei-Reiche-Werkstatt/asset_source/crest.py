
import bpy, math, numpy as np
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"M52-Test"/"v4"
bpy.ops.wm.read_factory_settings(use_empty=True)
def metal(name,rgb,m,r):
 mat=bpy.data.materials.new(name);mat.use_nodes=True
 p=mat.node_tree.nodes.get('Principled BSDF')
 for k,v in [('Base Color',(*rgb,1)),('Metallic',m),('Roughness',r)]:p.inputs[k].default_value=v
 return mat
brass=metal("Hammergold",(.83,.39,.066),.82,.33)
blue=metal("Emaille",(.014,.045,.089),.25,.25)
ivory=metal("Elfenbein",(.98,.85,.51),.05,.43)
def disc(r,z,m):
 bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=r,depth=.055,location=(0,0,z))
 bpy.context.object.data.materials.append(m)
disc(.42,0,brass);disc(.368,.035,blue)
for i in range(12):
 a=i*math.pi/6
 bpy.ops.mesh.primitive_cube_add(size=1,location=(.296*math.sin(a),.296*math.cos(a),.072))
 o=bpy.context.object;o.scale=(.035,.089 if i%3==0 else .058,.024);o.rotation_euler.z=-a;o.data.materials.append(ivory)
for a,l in [(.92,.24),(-1.06,.17)]:
 bpy.ops.mesh.primitive_cube_add(size=1,location=(l*.5*math.sin(a),l*.5*math.cos(a),.093))
 o=bpy.context.object;o.scale=(.04,l,.028);o.rotation_euler.z=-a;o.data.materials.append(brass)
disc(.046,.111,brass)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.join()
bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
bpy.context.object.name='Turmuhr'
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Turmuhr.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'turmuhr.glb'),export_format='GLB',export_yup=True)
y,x=np.indices((256,256))/256
u=x*4+.5*np.floor(y*4);v=y*4
h=np.minimum(1,np.minimum(abs(np.sin(u*np.pi)),abs(np.sin(v*np.pi)))*4)
h+=.06*np.sin(32*np.pi*x)*np.sin(16*np.pi*y)+.025*np.sin(84*np.pi*y)
n=np.stack([(np.roll(h,1,k)-np.roll(h,-1,k))*1.4 for k in (1,0)]+[np.ones_like(x)],axis=-1)
n=.5+.5*n/np.linalg.norm(n,axis=-1,keepdims=True)
img=bpy.data.images.new("Dachziegel",256,256,alpha=False)
img.colorspace_settings.name='Non-Color'
img.pixels.foreach_set(np.concatenate([n,np.ones((256,256,1))],axis=2).astype('float32').ravel())
img.filepath_raw=str(out/'ziegel_normal.png');img.file_format='PNG';img.save()