# Blender CPU composite of actual exported Godot meshes, not a game screenshot.
import bpy, json, os, math
from mathutils import Matrix, Vector
from pathlib import Path
src=Path(__file__).parent
records=json.loads((src/"m8_profession_geometry.json").read_text())
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
C=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
def lin(s): return s/12.92 if s<=.04045 else ((s+.055)/1.055)**2.4
def color(code):
    return tuple(lin(int(code[i:i+2],16)/255) for i in [0,2,4])+(1,)
mesh_data={}
for key,verts in records["meshes"].items():
    mesh=bpy.data.meshes.new("Godot_"+key)
    mesh.from_pydata([tuple(v) for v in verts],[],[(i,i+2,i+1) for i in range(0,len(verts),3)])
    mesh.update()
    mesh_data[key]=mesh
materials={}
def mat(code):
    if code not in materials:
        m=bpy.data.materials.new(code);m.diffuse_color=color(code);m.use_nodes=True
        bs=m.node_tree.nodes.get("Principled BSDF")
        bs.inputs["Base Color"].default_value=color(code);bs.inputs["Roughness"].default_value=.78
        materials[code]=m
    return materials[code]
groups=[[] for _ in range(9)]
for rec in records["objects"]:
    px,py,pz=rec["origin"]
    col=int(round(px/.75));row=int(round(pz/1.1))
    col=max(0,min(2,col));row=max(0,min(2,row));idx=row*3+col
    origin=Vector((px-col*.75,py,pz-row*1.1))
    B=Matrix(tuple(tuple(v) for v in rec["basis"])).transposed()
    transform=(C@B).to_4x4()
    transform.translation=C@origin
    ob=bpy.data.objects.new("ActualGodotMesh",mesh_data[rec["mesh"]].copy());bpy.context.collection.objects.link(ob)
    ob.matrix_world=transform;ob.data.materials.append(mat(rec["color"]))
    groups[idx].append(ob)
# Presentation plane and studio lighting, not a new game asset.
bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-.045))
bpy.context.object.data.materials.append(mat("a4ada6"))
scene=bpy.context.scene
scene.render.engine="CYCLES";scene.cycles.samples=20
scene.cycles.use_denoising=False
scene.render.resolution_x=430;scene.render.resolution_y=430;scene.render.resolution_percentage=100
scene.world.color=(.38,.38,.38)
def point(obj,target):obj.rotation_euler=(Vector(target)-obj.location).to_track_quat("-Z","Y").to_euler()
for loc,power,size,rgb in [((1.5,-2.5,4),460,3,(1.,.89,.77)),((-2,1.2,2),250,2,(.76,.86,1.)),((0,2.4,4.2),370,2,(1.,.92,.8))]:
    bpy.ops.object.light_add(type="AREA",location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape="DISK";l.data.size=size;l.data.color=rgb;point(l,(0,0,.4))
bpy.ops.object.camera_add(location=(1.15,-3.,1.62))
cam=bpy.context.object;point(cam,(0,0,.365));cam.data.type="ORTHO";cam.data.ortho_scale=1.04;scene.camera=cam
for i in range(9):
    for j,g in enumerate(groups):
        for ob in g:ob.hide_render=(i!=j)
    scene.render.filepath=str(src/f"m8_worker_{i}.png")
    bpy.ops.render.render(write_still=True)
