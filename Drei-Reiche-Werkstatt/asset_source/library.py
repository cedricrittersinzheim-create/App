"""Generate editable, separately grouped models from the verified game assets."""
import bpy, json, math
from pathlib import Path
src=Path(__file__).resolve().parents[1]
out=src.parent/'Werkstatt-Test'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
catalog=json.loads((src/'catalogue.json').read_text())
count=0
for row,culture in enumerate(['alpine','highland','river']):
 group=bpy.data.collections.new(culture)
 scene.collection.children.link(group)
 for i,(kind,plan) in enumerate((k,v) for k,v in catalog[culture].items() if v['enabled']):
  path=src/'assets_m8'/culture/(kind+'.glb')
  before=set(bpy.data.objects)
  bpy.ops.import_scene.gltf(filepath=str(path))
  objs=set(bpy.data.objects)-before
  assert any(o.type=='MESH' for o in objs),kind
  title=f'{culture} · {plan["name"]}'
  coll=bpy.data.collections.new(title)
  group.children.link(coll)
  base=bpy.data.objects.new(title,None)
  coll.objects.link(base)
  base['paket_key']=f'building/{culture}/{kind}'
  for o in objs:
   for c in list(o.users_collection):c.objects.unlink(o)
   coll.objects.link(o)
   if not o.parent:o.parent=base
   if o.type=='MESH' and any(k in o.name.lower() for k in ['roof','wood','stone','timber','slate','trim']):
    bevel=o.modifiers.new('Kantenlicht','BEVEL')
    bevel.width=.012
    bevel.segments=2
    bevel.limit_method='ANGLE'
    bevel.angle_limit=math.radians(42)
  base.location=((i%8)*9,(row*6+i//8)*9,0)
  count+=1
assert count==113,count
for img in bpy.data.images:
 if img.source=='FILE' and not img.packed_file and img.has_data:img.pack()
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Gebaeudebibliothek.blend'),compress=True)
print('LIBRARY_PASS',count)
