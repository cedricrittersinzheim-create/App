"""Blender background export of one owned model. Does not save the opened .blend."""
import bpy,sys,json
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
key,directory=sys.argv[sys.argv.index('--')+1:]
entry=next(item for item in json.loads((root/'building_manifest.json').read_text()) if item['id']==key)
scene=bpy.context.scene
if scene.unit_settings.scale_length!=1:raise ValueError('1 Blender unit must equal one metre')
parts=[o for o in scene.objects if o.type=='MESH' and not o.hide_render]
if not parts:raise ValueError('No mesh')
bpy.ops.object.select_all(action='DESELECT')
for part in parts:
 if part.animation_data or part.modifiers or part.parent or part.constraints:
  raise ValueError('Use independent static components with applied modifiers and no parents: '+part.name)
 if not part.data.uv_layers:raise ValueError('UV0 missing: '+part.name)
 if not part.material_slots:raise ValueError('No material: '+part.name)
 for slot in part.material_slots:
  if not slot.material or not slot.material.node_tree:raise ValueError('PBR material required')
  for n in slot.material.node_tree.nodes:
   if n.type=='TEX_IMAGE' and n.image:
    for output in n.outputs:
     for link in output.links:
      if link.to_socket.name=='Base Color' and n.image.colorspace_settings.name!='sRGB':raise ValueError('Base Color must be sRGB')
      if link.to_socket.name in ('Metallic','Roughness') or link.to_node.type=='NORMAL_MAP':
       if not n.image.colorspace_settings.is_data:raise ValueError('Non-Color map required')
 part.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
points=[o.matrix_world@Vector(c) for o in parts for c in o.bound_box]
lo=Vector([min(p[k] for p in points) for k in range(3)])
hi=Vector([max(p[k] for p in points) for k in range(3)])
offset=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
for part in parts:part.location-=offset
bpy.context.view_layer.update()
path=Path(directory)/entry['delivery']
path.parent.mkdir(parents=True,exist_ok=True)
if path.exists():raise FileExistsError(path)
result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_yup=True,export_animations=False,export_texcoords=True,export_normals=True,export_tangents=True,export_image_format='AUTO')
if 'FINISHED' not in result:raise RuntimeError(result)
print('Export',path)
