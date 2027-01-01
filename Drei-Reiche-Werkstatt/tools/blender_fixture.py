"""Generate an original test block in a factory-startup Blender process."""
import bpy,sys,json
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
spec=next(x for x in json.loads((root/'building_manifest.json').read_text()) if x['id']=='building/alpine/well')
bpy.ops.wm.read_factory_settings(use_empty=True)
w,h,d=spec['target_m']
bpy.ops.mesh.primitive_cube_add(size=1)
obj=bpy.context.object
obj.dimensions=(w,d,h)
mat=bpy.data.materials.new('Werkstatt Ton')
obj.data.materials.append(mat)
mat.use_nodes=True
nodes=mat.node_tree.nodes
link=mat.node_tree.links.new
bsdf=nodes.get('Principled BSDF')
def texture(name,rgba,color=False):
 img=bpy.data.images.new(name,16,16)
 img.colorspace_settings.name='sRGB' if color else 'Non-Color'
 img.pixels=list(rgba)*256
 img.pack()
 node=nodes.new('ShaderNodeTexImage')
 node.image=img
 return node.outputs[0]
link(texture('Ton',(.68,.28,.12,1),True),bsdf.inputs['Base Color'])
n=nodes.new('ShaderNodeNormalMap')
link(texture('Normal',(.5,.5,1,1)),n.inputs['Color'])
link(n.outputs[0],bsdf.inputs['Normal'])
sep=nodes.new('ShaderNodeSeparateColor')
link(texture('ORM',(1,.72,0,1)),sep.inputs[0])
link(sep.outputs[1],bsdf.inputs['Roughness'])
link(sep.outputs[2],bsdf.inputs['Metallic'])
group=bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
group.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
ao=nodes.new('ShaderNodeGroup')
ao.node_tree=group
link(sep.outputs[0],ao.inputs[0])
out=Path(sys.argv[-1])
(out/'paket.json').write_text(json.dumps({'format':1,'active':True,'source':'Werkstatt Testkörper','assets':{spec['id']:spec['delivery']}}))
