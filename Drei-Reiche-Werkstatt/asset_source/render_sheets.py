import bpy, json, math, sys, os
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).parent.parent
manifest=json.load(open(ROOT/'building_manifest.json'))
# Actual GLB imports rendered on separate plates, not an in-game screenshot.
def mat(name,col):
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*col,1);return m
for culture in ['alpine','highland','river']:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 entries=[i for i in manifest if i['culture']==culture]
 scene=bpy.context.scene
 scene.render.engine='CYCLES';scene.cycles.samples=10;scene.cycles.use_denoising=False;scene.render.resolution_x=2500;scene.render.resolution_y=2500;scene.render.resolution_percentage=100
 scene.world.color=(.3,.3,.3)
 camloc=Vector((7,-10,9)).normalized()*80
 bpy.ops.object.camera_add(location=camloc);cam=bpy.context.object;cam.rotation_euler=(-camloc).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=54.6;scene.camera=cam
 right=cam.rotation_euler.to_matrix()@Vector((1,0,0));up=cam.rotation_euler.to_matrix()@Vector((0,1,0));forward=Vector((up.x,up.y,0)).normalized();vscale=up.dot(forward)
 grass=mat('Catalog turf',(.19,.28,.14));earth=mat('Earth edge',(.34,.24,.14));paper=mat('Background',(.11,.15,.13));ink=mat('Label',(.82,.83,.70));ink2=mat('Title',(.94,.88,.68))
 for n,rec in enumerate(entries):
  row,col=divmod(n,6);sx=(col-2.5)*7.75;sy=(2.5-row)*8.3+.1
  p=right*sx+forward*(sy/vscale)
  prev=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(ROOT/rec['path']));new=[o for o in bpy.data.objects if o not in prev]
  # Normalize by largest horizontal extent and height, so architectural scale differences remain visible.
  scale=min(1.,5.3/max(rec['width'],rec['depth']),4.8/rec['height'])
  for o in new:
   if o.parent is None:
    o.location*=scale;o.location+=p;o.scale*=scale
  # Calculate thin hexagonal turf base.
  bpy.ops.mesh.primitive_cylinder_add(vertices=6,radius=3.0,depth=.17,location=(p.x,p.y,-.115));o=bpy.context.object;o.scale=(1.03,1.03,1.);o.data.materials.append(grass)
  # Facing camera labels at projected lower edge.
  label=p-forward*(3.25/vscale)+Vector((0,0,.03));bpy.ops.object.text_add(location=label,rotation=cam.rotation_euler);o=bpy.context.object;o.data.body=rec['name'];o.data.align_x='CENTER';o.data.align_y='CENTER';o.data.size=.40 if len(rec['name'])>18 else .48;o.data.materials.append(ink)
 title=forward*(26.5/vscale)+Vector((0,0,.04));bpy.ops.object.text_add(location=title,rotation=cam.rotation_euler);o=bpy.context.object;o.data.body={'alpine':'ALPENBUND','highland':'HOCHLANDCLANS','river':'FLUSSREICH'}[culture]+'  |  M8 · '+str(len(entries))+' Originalmodelle';o.data.align_x='CENTER';o.data.align_y='CENTER';o.data.size=.95;o.data.materials.append(ink2)
 bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.24));bpy.context.object.data.materials.append(paper)
 bpy.ops.object.light_add(type='SUN',location=(10,-15,20));o=bpy.context.object;o.rotation_euler=(math.radians(24),math.radians(-24),math.radians(-25));o.data.energy=2.8;o.data.angle=.3
 bpy.ops.object.light_add(type='AREA',location=(-3,3,18));o=bpy.context.object;o.data.energy=3500;o.data.shape='DISK';o.data.size=15
 scene.render.filepath=str(ROOT/f'M8-Gebaeude-Katalog-{culture}.png');bpy.ops.render.render(write_still=True);print('RENDERED',culture,flush=True)
