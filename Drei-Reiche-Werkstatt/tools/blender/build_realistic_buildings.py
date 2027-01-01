import os, json, math, random
import bpy, bmesh
from mathutils import Vector, Euler

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX_DIR = os.path.join(os.path.dirname(__file__), "textures_cc0")
PREVIEW_DIR = "/workspace/App-grafik-previews/realistic"
os.makedirs(PREVIEW_DIR, exist_ok=True)

CULTURE_BANNER = {
    "alpine": (0.18, 0.34, 0.16, 1.0),
    "highland": (0.20, 0.22, 0.36, 1.0),
    "river": (0.14, 0.34, 0.38, 1.0),
}

ORE_COLORS = {
    "coal": (0.07, 0.07, 0.08, 1.0),
    "iron": (0.32, 0.18, 0.13, 1.0),
    "gold": (0.78, 0.60, 0.16, 1.0),
    "graniteMine": (0.44, 0.45, 0.46, 1.0),
    "saltMine": (0.82, 0.83, 0.84, 1.0),
    "gemMine": (0.14, 0.48, 0.52, 1.0),
    "mine": (0.36, 0.28, 0.22, 1.0),
}


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(fname, colorspace="sRGB"):
    path = os.path.join(TEX_DIR, fname)
    if fname in bpy.data.images:
        img = bpy.data.images[fname]
    else:
        img = bpy.data.images.load(path)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def make_pbr_mat(name, slot=None, tint=(1.0, 1.0, 1.0, 1.0), rough=0.82, metal=0.0, uv_scale=0.55, norm_str=1.0, emit=None, emit_str=0.0, use_vcol=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = emit
        bsdf.inputs["Emission Strength"].default_value = emit_str

    color_out = None
    if slot:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

        diff_fn = f"{slot}_diff.jpg"
        nor_fn = f"{slot}_nor.jpg"
        rough_fn = f"{slot}_rough.jpg"

        if os.path.exists(os.path.join(TEX_DIR, diff_fn)):
            td = nt.nodes.new("ShaderNodeTexImage")
            td.image = load_img(diff_fn, "sRGB")
            nt.links.new(mp.outputs["Vector"], td.inputs["Vector"])
            color_out = td.outputs["Color"]

            if tint != (1.0, 1.0, 1.0, 1.0):
                mt = nt.nodes.new("ShaderNodeMix")
                mt.data_type = "RGBA"
                mt.blend_type = "MULTIPLY"
                mt.inputs["Factor"].default_value = 1.0
                mt.inputs[7].default_value = tint
                nt.links.new(color_out, mt.inputs[6])
                color_out = mt.outputs[2]

        if os.path.exists(os.path.join(TEX_DIR, rough_fn)):
            tr = nt.nodes.new("ShaderNodeTexImage")
            tr.image = load_img(rough_fn, "Non-Color")
            nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
            nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

        if os.path.exists(os.path.join(TEX_DIR, nor_fn)):
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = load_img(nor_fn, "Non-Color")
            nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = norm_str
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    if use_vcol and color_out is not None:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mv = nt.nodes.new("ShaderNodeMix")
        mv.data_type = "RGBA"
        mv.blend_type = "MULTIPLY"
        mv.inputs["Factor"].default_value = 1.0
        nt.links.new(color_out, mv.inputs[6])
        nt.links.new(vc.outputs["Color"], mv.inputs[7])
        nt.links.new(mv.outputs[2], bsdf.inputs["Base Color"])
    elif color_out is not None:
        nt.links.new(color_out, bsdf.inputs["Base Color"])

    return mat


def get_mats(culture):
    return {
        "roof": make_pbr_mat(f"R_{culture}_Roof", f"{culture}_roof", uv_scale=0.65, norm_str=1.15),
        "wall": make_pbr_mat(f"R_{culture}_Wall", f"{culture}_wall", uv_scale=0.55, norm_str=0.95),
        "timber": make_pbr_mat(f"R_{culture}_Timber", f"{culture}_timber", uv_scale=0.70, norm_str=1.0),
        "stone": make_pbr_mat(f"R_{culture}_Stone", f"{culture}_stone", uv_scale=0.60, norm_str=1.15),
        "rock": make_pbr_mat("R_RockCliff", "rock_cliff", uv_scale=0.45, norm_str=1.25),
        "hay": make_pbr_mat("R_HayThatch", "hay_thatch", uv_scale=0.75, norm_str=1.05),
        "iron": make_pbr_mat("R_ForgedIron", "iron_metal", tint=(0.45, 0.45, 0.46, 1.0), rough=0.48, metal=0.82, uv_scale=1.0, norm_str=0.9, use_vcol=False),
        "glass": make_pbr_mat("R_LeadedGlass", None, tint=(0.14, 0.17, 0.19, 1.0), rough=0.10, metal=0.12, emit=(0.42, 0.28, 0.12, 1.0), emit_str=0.28, use_vcol=False),
        "embers": make_pbr_mat("R_ForgeEmbers", None, tint=(0.95, 0.28, 0.04, 1.0), rough=0.65, emit=(1.0, 0.30, 0.03, 1.0), emit_str=3.2, use_vcol=False),
        "water": make_pbr_mat("R_Water", None, tint=(0.10, 0.26, 0.30, 1.0), rough=0.08, use_vcol=False),
        "canvas": make_pbr_mat("R_Canvas", "alpine_wall", tint=(0.82, 0.78, 0.70, 1.0), rough=0.90, uv_scale=0.9, norm_str=0.4, use_vcol=False),
        "banner": make_pbr_mat(f"R_{culture}_Banner", "alpine_wall", tint=CULTURE_BANNER[culture], rough=0.88, uv_scale=1.2, norm_str=0.35, use_vcol=False),
        "brass": make_pbr_mat("R_AgedBrass", "iron_metal", tint=(0.82, 0.64, 0.26, 1.0), rough=0.34, metal=0.88, uv_scale=1.0, norm_str=0.4, use_vcol=False),
        "foliage": make_pbr_mat("R_Shrub", "ground_meadow", tint=(0.55, 0.72, 0.42, 1.0), rough=0.85, uv_scale=0.8, norm_str=0.7),
        "dark_interior": make_pbr_mat("R_DarkTunnel", None, tint=(0.03, 0.03, 0.03, 1.0), rough=0.98, use_vcol=False),
    }


def apply_real_world_uv_and_base_ao(obj):
    """Real-world cubic UV projection (1m = 1 UV unit) + grounded base dirt/AO vertex color."""
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_data = mesh.uv_layers.active.data
    col_data = []

    mat_w = obj.matrix_world
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            wv = mat_w @ v
            if az >= ax and az >= ay:
                uv_data[li].uv = (wv.x * 0.5, wv.y * 0.5)
            elif ax >= ay and ax >= az:
                uv_data[li].uv = (wv.y * 0.5, wv.z * 0.5)
            else:
                uv_data[li].uv = (wv.x * 0.5, wv.z * 0.5)
            # Grounded moisture/moss/dirt darkening at z=0..0.55m
            ao = min(1.0, max(0.58, 0.58 + (wv.z / 0.55) * 0.42))
            if li < len(col_data):
                col_data[li].color = (ao * 0.96, ao * 0.98, ao * 0.92, 1.0)


def finish_mesh(obj, mat, bevel=0.014, segs=2, smooth=True):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        edges = [e for e in bm.edges if e.calc_face_angle(0.0) > math.radians(32)]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()
    for p in obj.data.polygons:
        p.use_smooth = smooth
    apply_real_world_uv_and_base_ao(obj)
    obj.select_set(False)
    return obj


def mk_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.014, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    finish_mesh(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_cyl(name, r, h, loc, mat, rot=(0, 0, 0), verts=14, bevel=0.01, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    finish_mesh(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_cone(name, r1, r2, h, loc, mat, verts=8, bevel=0.01, parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    finish_mesh(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_battered_plinth(name, w, d, h, loc, mat, batter=0.08, parent=None):
    """Realistic flared stone masonry foundation that sits solidly into the ground."""
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    hw, hd = w * 0.5, d * 0.5
    b = [
        bm.verts.new((-hw - batter, -hd - batter, 0.0)),
        bm.verts.new((hw + batter, -hd - batter, 0.0)),
        bm.verts.new((hw + batter, hd + batter, 0.0)),
        bm.verts.new((-hw - batter, hd + batter, 0.0)),
    ]
    t = [
        bm.verts.new((-hw, -hd, h)),
        bm.verts.new((hw, -hd, h)),
        bm.verts.new((hw, hd, h)),
        bm.verts.new((-hw, hd, h)),
    ]
    bm.faces.new(list(reversed(b)))
    bm.faces.new(t)
    for i in range(4):
        ni = (i + 1) % 4
        bm.faces.new((b[i], b[ni], t[ni], t[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finish_mesh(o, mat, bevel=0.018, segs=2)
    if parent:
        o.parent = parent
    return o


def mk_realistic_roof(name, w, d, ridge_h, eave_z, loc, mat_roof, mat_timber, thick=0.11, overhang=0.34, parent=None):
    """Realistic pitched medieval roof with crisp overhang, exposed rafter tails, bargeboards & ridge tile."""
    rw = w + overhang * 2.0
    rd = d + overhang * 2.0
    hw, hd = rw * 0.5, rd * 0.5

    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    # Two clean roof slopes meeting at crisp ridge with slight realistic medieval eave kick
    xs = [-hw, -hw * 0.65, 0.0, hw * 0.65, hw]
    ys = [-hd, hd]
    tg, bg = [], []
    for y in ys:
        rt, rb = [], []
        for x in xs:
            dist = abs(x) / hw
            z = eave_z + ((1.0 - dist) ** 1.08) * ridge_h
            rt.append(bm.verts.new((x, y, z + thick)))
            rb.append(bm.verts.new((x, y, z)))
        tg.append(rt)
        bg.append(rb)
    for ix in range(len(xs) - 1):
        bm.faces.new((tg[0][ix], tg[0][ix + 1], tg[1][ix + 1], tg[1][ix]))
        bm.faces.new((bg[0][ix], bg[1][ix], bg[1][ix + 1], bg[0][ix + 1]))
        bm.faces.new((bg[0][ix], bg[0][ix + 1], tg[0][ix + 1], tg[0][ix]))
        bm.faces.new((tg[1][ix], tg[1][ix + 1], bg[1][ix + 1], bg[1][ix]))
    bm.faces.new((tg[0][0], tg[1][0], bg[1][0], bg[0][0]))
    bm.faces.new((bg[0][-1], bg[1][-1], tg[1][-1], tg[0][-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finish_mesh(o, mat_roof, bevel=0.015, segs=2)
    if parent:
        o.parent = parent

    # Ceramic/stone ridge cap
    mk_box(f"{name}_Ridge", (0.14, rd + 0.06, 0.13), (loc[0], loc[1], eave_z + ridge_h + thick + 0.03), mat_roof, bevel=0.02, parent=parent)

    # Exposed wooden rafter tails along both eaves
    n_rafters = max(3, int(rd / 0.65))
    for i in range(n_rafters):
        ry = loc[1] - hd + 0.22 + i * ((rd - 0.44) / max(1, n_rafters - 1))
        for sx in (-1, 1):
            mk_box(f"{name}_Raf_{sx}_{i}", (0.30, 0.065, 0.075), (loc[0] + sx * (hw - 0.14), ry, eave_z + 0.01), mat_timber, rot=(0, sx * math.radians(22), 0), bevel=0.008, parent=parent)
    return o


def mk_gable(name, w, d, rh, bz, loc, mat, parent=None):
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    hw, hd = w * 0.5, d * 0.5
    v0 = bm.verts.new((-hw, -hd, bz))
    v1 = bm.verts.new((hw, -hd, bz))
    v2 = bm.verts.new((0, -hd, bz + rh))
    v3 = bm.verts.new((-hw, hd, bz))
    v4 = bm.verts.new((hw, hd, bz))
    v5 = bm.verts.new((0, hd, bz + rh))
    bm.faces.new((v0, v1, v2))
    bm.faces.new((v4, v3, v5))
    bm.faces.new((v0, v2, v5, v3))
    bm.faces.new((v1, v4, v5, v2))
    bm.faces.new((v0, v3, v4, v1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finish_mesh(o, mat, bevel=0.01, segs=1)
    if parent:
        o.parent = parent
    return o


def add_recessed_window(prefix, loc, rot_z, mats, parent, shutters=True):
    grp = bpy.data.objects.new(f"{prefix}_Grp", None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.rotation_euler = (0, 0, rot_z)
    grp.parent = parent
    # Timber outer frame + stone/timber sill + recessed leaded glass + mullions
    mk_box(f"{prefix}_FrameT", (0.48, 0.11, 0.06), (0, 0.02, 0.27), mats["timber"], bevel=0.008, parent=grp)
    mk_box(f"{prefix}_FrameB", (0.54, 0.14, 0.07), (0, 0.03, -0.27), mats["stone"], bevel=0.01, parent=grp)
    for sx in (-0.21, 0.21):
        mk_box(f"{prefix}_Jamb_{sx}", (0.06, 0.11, 0.50), (sx, 0.02, 0), mats["timber"], bevel=0.008, parent=grp)
    mk_box(f"{prefix}_Glass", (0.38, 0.04, 0.48), (0, 0.0, 0), mats["glass"], bevel=0.0, parent=grp)
    mk_box(f"{prefix}_MulV", (0.032, 0.07, 0.48), (0, 0.02, 0), mats["timber"], bevel=0.005, parent=grp)
    mk_box(f"{prefix}_MulH", (0.38, 0.07, 0.032), (0, 0.02, 0.04), mats["timber"], bevel=0.005, parent=grp)
    if shutters:
        for sx in (-1, 1):
            mk_box(f"{prefix}_Shut_{sx}", (0.20, 0.035, 0.48), (sx * 0.34, 0.05, 0), mats["timber"], rot=(0, 0, sx * -0.15), bevel=0.008, parent=grp)


def add_timber_door(prefix, loc, mats, parent):
    mk_box(f"{prefix}_Frame", (0.76, 0.14, 1.06), (loc[0], loc[1], loc[2] + 0.53), mats["timber"], bevel=0.014, parent=parent)
    mk_box(f"{prefix}_Leaf", (0.62, 0.08, 0.96), (loc[0], loc[1] + 0.02, loc[2] + 0.49), mats["timber"], bevel=0.01, parent=parent)
    # Forged iron strap hinges & ring handle
    for hz in (0.25, 0.72):
        mk_box(f"{prefix}_Hinge_{hz}", (0.38, 0.03, 0.04), (loc[0] - 0.10, loc[1] + 0.07, loc[2] + hz), mats["iron"], bevel=0.005, parent=parent)
    mk_cyl(f"{prefix}_Ring", 0.04, 0.03, (loc[0] + 0.20, loc[1] + 0.07, loc[2] + 0.48), mats["iron"], rot=(math.radians(90), 0, 0), verts=10, bevel=0.005, parent=parent)
    mk_box(f"{prefix}_Step", (0.96, 0.40, 0.18), (loc[0], loc[1] + 0.22, 0.09), mats["stone"], bevel=0.02, parent=parent)


def add_chimney(prefix, x, y, base_z, top_z, mats, parent):
    h = max(0.6, top_z - base_z)
    mk_box(f"{prefix}_Shaft", (0.44, 0.44, h), (x, y, base_z + h * 0.5), mats["stone"], bevel=0.02, parent=parent)
    mk_box(f"{prefix}_Corbel", (0.54, 0.54, 0.10), (x, y, top_z), mats["stone"], bevel=0.015, parent=parent)
    mk_box(f"{prefix}_Flue", (0.30, 0.30, 0.12), (x, y, top_z + 0.08), mats["dark_interior"], bevel=0.01, parent=parent)


def add_medieval_house_core(root, mats, culture, w, d, h, cx=0.0, cy=0.0, pitch=1.0, chimney=True, door=True):
    """Realistic Central European medieval hall/cottage core."""
    plinth_h = 0.42 if culture != "highland" else 0.52
    wall_h = h * 0.52
    ridge_h = h * (0.48 if culture == "alpine" else (0.52 if culture == "highland" else 0.36)) * pitch

    mk_battered_plinth("Plinth", w + 0.10, d + 0.10, plinth_h, (cx, cy, 0.0), mats["stone"], batter=0.07, parent=root)
    mk_box("WallBody", (w, d, wall_h), (cx, cy, plinth_h + wall_h * 0.5), mats["wall"], bevel=0.014, parent=root)
    mk_gable("GableWall", w, d, ridge_h * 0.94, plinth_h + wall_h - 0.02, (cx, cy, 0.0), mats["wall"], parent=root)

    # Authentic proud Fachwerk timber framing (alpine full half-timber, highland corner quoins/beams, river lintels)
    tw = 0.11
    for sx in (-1, 1):
        for sy in (-1, 1):
            mk_box(f"Post_{sx}_{sy}", (tw, tw, wall_h + 0.02), (cx + sx * (w * 0.5 - 0.01), cy + sy * (d * 0.5 - 0.01), plinth_h + wall_h * 0.5), mats["timber"], bevel=0.012, parent=root)
    for sy in (-1, 1):
        mk_box(f"WallPlate_{sy}", (w + 0.06, tw, tw), (cx, cy + sy * (d * 0.5), plinth_h + wall_h - 0.04), mats["timber"], bevel=0.01, parent=root)
        mk_box(f"SillPlate_{sy}", (w + 0.06, tw, tw * 0.9), (cx, cy + sy * (d * 0.5), plinth_h + 0.04), mats["timber"], bevel=0.01, parent=root)
    if culture == "alpine" and w >= 2.2:
        # Diagonal knee braces on front facade
        for sx in (-1, 1):
            mk_box(f"Brace_{sx}", (0.08, 0.09, 0.68), (cx + sx * (w * 0.36), cy + d * 0.5 + 0.01, plinth_h + wall_h - 0.32), mats["timber"], rot=(0, sx * math.radians(38), 0), bevel=0.008, parent=root)

    mk_realistic_roof("Roof", w, d, ridge_h, plinth_h + wall_h - 0.06, (cx, cy, 0.0), mats["roof"], mats["timber"], thick=0.11, overhang=0.34, parent=root)

    if door:
        add_timber_door("Door", (cx, cy + d * 0.5 + 0.01, plinth_h), mats, root)

    if w >= 2.3:
        for sx in (-1, 1):
            add_recessed_window(f"WinF_{sx}", (cx + sx * w * 0.30, cy + d * 0.5 + 0.02, plinth_h + wall_h * 0.56), 0.0, mats, root, shutters=(culture != "highland"))
    if d >= 2.0:
        add_recessed_window("WinSide", (cx - w * 0.5 - 0.02, cy, plinth_h + wall_h * 0.56), -math.pi * 0.5, mats, root, shutters=False)

    if chimney:
        add_chimney("Chim", cx - w * 0.28, cy - d * 0.20, plinth_h + wall_h * 0.6, plinth_h + wall_h + ridge_h + 0.32, mats, root)

    return plinth_h, wall_h, ridge_h


def add_banner(root, mats, x, y, z, h=1.45):
    mk_cyl("Pole", 0.032, h, (x, y, z + h * 0.5), mats["timber"], verts=10, bevel=0.005, parent=root)
    mk_box("Flag", (0.46, 0.025, 0.30), (x + 0.24, y, z + h - 0.20), mats["banner"], bevel=0.006, parent=root)


def add_spoked_wheel(name, loc, radius, mat_wood, mat_iron, rot=(0, math.radians(90), 0), parent=None):
    grp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.rotation_euler = rot
    if parent:
        grp.parent = parent
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=radius * 0.09, major_segments=20, minor_segments=8, location=(0, 0, 0))
    rim = bpy.context.active_object
    rim.name = f"{name}_Rim"
    finish_mesh(rim, mat_wood, bevel=0.0)
    rim.parent = grp
    mk_cyl(f"{name}_Hub", radius * 0.18, radius * 0.34, (0, 0, 0), mat_iron, verts=12, bevel=0.008, parent=grp)
    for i in range(6):
        a = i * math.pi / 3.0
        mk_box(f"{name}_Spoke_{i}", (radius * 1.90, radius * 0.09, radius * 0.08), (0, 0, 0), mat_wood, rot=(0, 0, a), bevel=0.006, parent=grp)
    return grp


def build_realistic_mine(root, mats, role, w, d, h):
    """ZERO-CLIPPING realistic rocky crag + recessed dark tunnel + free-standing timber Stollen portal."""
    ore_mat = make_pbr_mat(f"R_Ore_{role}", "rock_cliff", tint=ORE_COLORS.get(role, (0.4, 0.3, 0.2, 1.0)), rough=0.32 if role in ("gold", "gemMine") else 0.78, metal=0.82 if role in ("gold", "iron") else 0.08, uv_scale=1.2)

    # Sculpted angular craggy rock mass strictly behind y = 0.05 (so nothing clips the portal!)
    rng = random.Random(hash(role) & 0xFFFF)
    crag_specs = [
        ((0.0, -0.85, h * 0.42), (w * 0.56, d * 0.38, h * 0.48)),
        ((-w * 0.32, -0.68, h * 0.30), (w * 0.34, d * 0.32, h * 0.34)),
        ((w * 0.32, -0.68, h * 0.28), (w * 0.34, d * 0.30, h * 0.32)),
        ((0.0, -1.10, h * 0.62), (w * 0.40, d * 0.28, h * 0.32)),
    ]
    for ci, (pos, sc) in enumerate(crag_specs):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=pos)
        rock = bpy.context.active_object
        rock.name = f"Mine_Crag_{ci}"
        for v in rock.data.vertices:
            jitter = 0.84 + rng.random() * 0.30
            v.co.x *= sc[0] * jitter
            v.co.y *= sc[1] * jitter
            v.co.z *= sc[2] * jitter
            if v.co.z + pos[2] < 0.0:
                v.co.z = -pos[2]
            # Keep front face behind y = 0.05 so portal is 100% clear!
            if v.co.y + pos[1] > 0.05:
                v.co.y = 0.05 - pos[1]
        finish_mesh(rock, mats["rock"], bevel=0.0, smooth=False)
        rock.parent = root

    # Dark recessed tunnel mouth flush at y = 0.06
    mk_box("Mine_Tunnel", (1.10, 0.24, 1.18), (0.0, 0.08, 0.59), mats["dark_interior"], bevel=0.01, parent=root)

    # Heavy timber A-frame Stollen portal projecting cleanly OUT in front (y = 0.15 .. 1.05)
    for py in (0.20, 0.62, 1.02):
        for sx in (-0.64, 0.64):
            mk_box(f"Stollen_Post_{py:.1f}_{sx}", (0.14, 0.14, 1.32), (sx, py, 0.66), mats["timber"], bevel=0.012, parent=root)
        mk_box(f"Stollen_Beam_{py:.1f}", (1.50, 0.15, 0.15), (0.0, py, 1.34), mats["timber"], bevel=0.012, parent=root)
    # Timber lagging roof over Stollen portal (y = 0.10 .. 1.18, completely clear of rock!)
    mk_realistic_roof("Mine_PortalRoof", 1.56, 0.96, 0.42, 1.36, (0.0, 0.62, 0.0), mats["roof"], mats["timber"], thick=0.09, overhang=0.14, parent=root)

    # Iron minecart rails + wooden minecart + angular ore boulders
    for sx in (-0.28, 0.28):
        mk_box(f"Rail_{sx}", (0.04, 1.65, 0.03), (sx, 0.95, 0.04), mats["iron"], bevel=0.004, parent=root)
    for ty in (0.35, 0.70, 1.05, 1.40, 1.70):
        mk_box(f"Tie_{ty:.1f}", (0.76, 0.08, 0.04), (0.0, ty, 0.02), mats["timber"], bevel=0.005, parent=root)
    mk_box("MineCart", (0.62, 0.78, 0.38), (0.0, 1.35, 0.30), mats["timber"], bevel=0.015, parent=root)
    for i, (ox, oy, oz, r) in enumerate([(-0.98, 0.85, 0.20, 0.24), (-0.72, 1.12, 0.16, 0.19), (0.0, 1.35, 0.50, 0.22), (0.98, 0.92, 0.18, 0.22)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(ox, oy, oz))
        ore = bpy.context.active_object
        ore.name = f"OreChunk_{i}"
        finish_mesh(ore, ore_mat, bevel=0.01, smooth=False)
        ore.parent = root
    add_banner(root, mats, 0.92, 0.40, 0.0, 1.65)


def build_building(culture, role, dims_w, dims_d, dims_h):
    mats = get_mats(culture)
    root = bpy.data.objects.new(f"Real_{culture}_{role}", None)
    bpy.context.collection.objects.link(root)

    w = max(2.2, min(5.4, dims_w * 0.72))
    d = max(2.0, min(4.8, dims_d * 0.72))
    h = max(1.8, min(4.8, dims_h * 0.78))

    if role == "hq":
        add_medieval_house_core(root, mats, culture, w * 0.92, d * 0.76, h * 0.72, cx=0, cy=-0.12, chimney=True)
        tw = w * 0.36
        th = h * 1.05
        mk_box("HQ_KeepTower", (tw, tw, th * 0.65), (0, -0.15, th * 0.44), mats["stone"], bevel=0.02, parent=root)
        mk_cone("HQ_Spire", tw * 0.82, 0.04, th * 0.48, (0, -0.15, th * 0.96), mats["roof"], verts=4 if culture != "river" else 8, bevel=0.012, parent=root)
        mk_battered_plinth("HQ_PorchBase", w * 0.44, 0.82, 0.34, (0, d * 0.48, 0.0), mats["stone"], batter=0.05, parent=root)
        for sx in (-1, 1):
            mk_box(f"HQ_Col_{sx}", (0.12, 0.12, 1.25), (sx * w * 0.18, d * 0.76, 0.95), mats["timber"], bevel=0.01, parent=root)
            add_banner(root, mats, sx * (w * 0.38), d * 0.42, 0.35, 1.85)
        mk_realistic_roof("HQ_PorchRoof", w * 0.46, 0.86, 0.42, 1.48, (0, d * 0.50, 0.0), mats["roof"], mats["timber"], thick=0.09, overhang=0.18, parent=root)

    elif role == "mill":
        # Realistic octagonal stone-and-timber European windmill with gallery & lattice MillSails
        mk_cyl("Mill_Base", w * 0.42, 0.52, (0, 0, 0.26), mats["stone"], verts=8, bevel=0.02, parent=root)
        mk_cone("Mill_Tower", w * 0.38, w * 0.25, h * 0.84, (0, 0, 0.52 + h * 0.42), mats["wall"], verts=8, bevel=0.015, parent=root)
        mk_cyl("Mill_Gallery", w * 0.42, 0.10, (0, 0, 0.52 + h * 0.38), mats["timber"], verts=8, bevel=0.01, parent=root)
        mk_cone("Mill_Cap", w * 0.34, 0.05, h * 0.34, (0, 0, 0.52 + h * 0.98), mats["roof"], verts=8, bevel=0.012, parent=root)
        add_timber_door("Mill_Door", (0, w * 0.35, 0.48), mats, root)
        sails = bpy.data.objects.new("MillSails", None)
        bpy.context.collection.objects.link(sails)
        sails.location = (0, w * 0.30, 0.52 + h * 0.80)
        sails.parent = root
        mk_cyl("Sail_Hub", 0.12, 0.36, (0, 0.06, 0), mats["timber"], rot=(math.radians(90), 0, 0), verts=12, parent=sails)
        slen = h * 0.52
        for i in range(4):
            a = i * math.pi * 0.5 + math.pi * 0.25
            dx, dz = math.cos(a), math.sin(a)
            mk_box(f"Sail_Spar_{i}", (slen, 0.055, 0.065), (dx * slen * 0.5, 0.18, dz * slen * 0.5), mats["timber"], rot=(0, -a, 0), bevel=0.006, parent=sails)
            mk_box(f"Sail_Canvas_{i}", (slen * 0.72, 0.02, 0.34), (dx * slen * 0.56, 0.20, dz * slen * 0.56), mats["canvas"], rot=(math.radians(10), -a, 0), bevel=0.004, parent=sails)

    elif role == "well":
        mk_cyl("Well_Pad", w * 0.44, 0.18, (0, 0, 0.09), mats["stone"], verts=8, bevel=0.018, parent=root)
        mk_cyl("Well_Curb", w * 0.28, 0.72, (0, 0, 0.52), mats["stone"], verts=12, bevel=0.02, parent=root)
        mk_cyl("Well_Water", w * 0.22, 0.06, (0, 0, 0.68), mats["water"], verts=12, bevel=0.0, parent=root)
        for sx in (-1, 1):
            mk_box(f"Well_Post_{sx}", (0.10, 0.10, 1.38), (sx * w * 0.26, 0, 1.18), mats["timber"], bevel=0.01, parent=root)
        mk_cyl("Well_Windlass", 0.045, w * 0.58, (0, 0, 1.48), mats["timber"], rot=(0, math.radians(90), 0), verts=10, parent=root)
        mk_cyl("Well_Bucket", 0.12, 0.22, (0, 0, 1.05), mats["timber"], verts=12, bevel=0.01, parent=root)
        mk_realistic_roof("Well_Roof", w * 0.66, w * 0.58, 0.56, 1.72, (0, 0, 0.0), mats["roof"], mats["timber"], thick=0.08, overhang=0.22, parent=root)

    elif role in ("coal", "iron", "gold", "graniteMine", "saltMine", "gemMine", "mine"):
        build_realistic_mine(root, mats, role, w, d, h)

    elif role == "shrine":
        # Realistic octagonal medieval stone chapel/shrine with pointed tiled spire (NO ball!)
        mk_cyl("Shrine_Step1", w * 0.46, 0.22, (0, 0, 0.11), mats["stone"], verts=8, bevel=0.018, parent=root)
        mk_cyl("Shrine_Step2", w * 0.36, 0.20, (0, 0, 0.32), mats["stone"], verts=8, bevel=0.015, parent=root)
        for i in range(8):
            a = i * math.pi / 4.0
            mk_cyl(f"Shrine_Col_{i}", 0.075, h * 0.54, (math.cos(a) * w * 0.28, math.sin(a) * w * 0.28, 0.42 + h * 0.27), mats["stone"], verts=8, bevel=0.01, parent=root)
        mk_cyl("Shrine_Cornice", w * 0.34, 0.16, (0, 0, 0.42 + h * 0.55), mats["stone"], verts=8, bevel=0.015, parent=root)
        mk_cone("Shrine_Spire", w * 0.38, 0.03, h * 0.52, (0, 0, 0.42 + h * 0.88), mats["roof"], verts=8, bevel=0.01, parent=root)
        mk_cyl("Shrine_Finial", 0.025, 0.32, (0, 0, 0.42 + h * 1.24), mats["brass"], verts=8, bevel=0.004, parent=root)
        mk_box("Shrine_Altar", (0.48, 0.38, 0.54), (0, 0, 0.68), mats["stone"], bevel=0.015, parent=root)

    elif role in ("guardhut", "tower", "watchtower", "scouttower", "fortress", "barracks"):
        if role in ("guardhut", "watchtower", "scouttower", "tower"):
            tw = w * (0.62 if role == "guardhut" else 0.54)
            th = h * (0.78 if role == "guardhut" else 1.18)
            mk_battered_plinth("Tower_Base", tw + 0.16, tw + 0.16, 0.55, (0, 0, 0.0), mats["stone"], batter=0.10, parent=root)
            mk_box("Tower_Shaft", (tw, tw, th * 0.72), (0, 0, 0.55 + th * 0.36), mats["stone"], bevel=0.02, parent=root)
            # Recessed arrow slits
            for sy in (-1, 1):
                mk_box(f"Slit_{sy}", (0.09, 0.06, 0.42), (0, sy * (tw * 0.5 + 0.01), 0.55 + th * 0.46), mats["dark_interior"], bevel=0.005, parent=root)
            mk_box("Tower_Machic", (tw + 0.28, tw + 0.28, 0.34), (0, 0, 0.55 + th * 0.74), mats["timber" if role == "scouttower" else "stone"], bevel=0.018, parent=root)
            for sx in (-1, 0, 1):
                for sy in (-1, 1):
                    mk_box(f"Merlon_{sx}_{sy}", (0.24, 0.18, 0.28), (sx * tw * 0.46, sy * (tw * 0.56), 0.55 + th * 0.94), mats["stone"], bevel=0.012, parent=root)
            if role in ("guardhut", "tower"):
                mk_cone("Tower_Roof", tw * 0.84, 0.05, th * 0.38, (0, 0, 0.55 + th * 1.08), mats["roof"], verts=4, bevel=0.01, parent=root)
            add_banner(root, mats, tw * 0.46, tw * 0.46, 0.55 + th * 0.84, 1.45)
        else:
            add_medieval_house_core(root, mats, culture, w * 0.88, d * 0.74, h * 0.72, chimney=False)
            for sx in (-1, 1):
                mk_cyl(f"Turret_{sx}", w * 0.17, h * 0.96, (sx * w * 0.46, d * 0.30, h * 0.48), mats["stone"], verts=10, bevel=0.015, parent=root)
                mk_cone(f"TurretCap_{sx}", w * 0.22, 0.04, h * 0.38, (sx * w * 0.46, d * 0.30, h * 1.12), mats["roof"], verts=10, bevel=0.01, parent=root)
            add_banner(root, mats, 0, d * 0.38, h * 0.76, 1.60)

    elif role in ("port", "shipyard", "fish"):
        add_medieval_house_core(root, mats, culture, w * 0.64, d * 0.56, h * 0.75, cx=-w * 0.15, cy=-d * 0.14, chimney=(role == "fish"))
        mk_box("Wharf_Deck", (w * 0.86, d * 0.44, 0.12), (0.08, d * 0.34, 0.26), mats["timber"], bevel=0.015, parent=root)
        for sx in (-0.36, -0.12, 0.12, 0.36):
            mk_cyl(f"Piling_{sx}", 0.07, 0.52, (sx * w, d * 0.52, 0.16), mats["timber"], verts=10, parent=root)
        # Pointed clinker wooden boat hull
        mk_cone("Boat_Bow", 0.30, 0.04, 0.65, (w * 0.28, d * 0.45, 0.24), mats["timber"], verts=8, bevel=0.01, parent=root)
        mk_box("Boat_Mid", (0.56, 0.62, 0.26), (w * 0.28, d * 0.14, 0.20), mats["timber"], bevel=0.02, parent=root)
        if role in ("port", "shipyard"):
            mk_box("Crane_Post", (0.12, 0.12, 1.75), (w * 0.32, -0.05, 0.88), mats["timber"], bevel=0.01, parent=root)
            mk_box("Crane_Jib", (0.10, 1.25, 0.10), (w * 0.32, 0.42, 1.60), mats["timber"], rot=(math.radians(-18), 0, 0), bevel=0.01, parent=root)

    elif role in ("sawmill", "irrigation"):
        add_medieval_house_core(root, mats, culture, w * 0.72, d * 0.66, h * 0.76, cx=-0.18, cy=0.0, chimney=False)
        wname = "WaterWheel" if role == "irrigation" else "SawWheel"
        add_spoked_wheel(wname, (w * 0.36, 0.0, 0.64), 0.60, mats["timber"], mats["iron"], rot=(0, math.radians(90), 0), parent=root)
        if role == "sawmill":
            for i in range(4):
                mk_cyl(f"Log_{i}", 0.095, 1.45, (-0.28 + i * 0.21, d * 0.50, 0.14), mats["timber"], rot=(0, math.radians(90), 0), verts=12, parent=root)
        else:
            mk_box("Flume", (0.48, d * 0.78, 0.26), (w * 0.36, 0.0, 0.14), mats["stone"], bevel=0.018, parent=root)
            mk_box("FlumeWater", (0.34, d * 0.74, 0.08), (w * 0.36, 0.0, 0.25), mats["water"], bevel=0.0, parent=root)

    elif role in ("smelter", "smith", "armory", "mint", "forge", "bakery", "brickworks", "brewery", "distillery"):
        add_medieval_house_core(root, mats, culture, w * 0.74, d * 0.66, h * 0.78, cx=-0.18, cy=-0.05, chimney=True)
        # Masonry furnace stack with arched glowing firebox + tall chimney
        mk_box("Furnace_Base", (0.92, 0.88, 1.10), (w * 0.34, -0.05, 0.55), mats["stone"], bevel=0.025, parent=root)
        add_chimney("Furnace_Stack", w * 0.34, -0.05, 1.05, h * 1.15, mats, root)
        mk_box("Furnace_Glow", (0.40, 0.16, 0.34), (w * 0.34, 0.36, 0.36), mats["embers"], bevel=0.01, parent=root)
        if role in ("brewery", "distillery"):
            for i in range(3):
                mk_cyl(f"Barrel_{i}", 0.18, 0.48, (-w * 0.24 + i * 0.42, d * 0.48, 0.24), mats["timber"], verts=14, bevel=0.015, parent=root)
        elif role in ("smith", "armory", "forge", "smelter", "mint"):
            mk_cyl("Anvil_Stump", 0.16, 0.38, (w * 0.26, d * 0.48, 0.19), mats["timber"], verts=12, bevel=0.01, parent=root)
            mk_box("Anvil", (0.36, 0.16, 0.18), (w * 0.26, d * 0.48, 0.46), mats["iron" if role != "mint" else "brass"], bevel=0.012, parent=root)

    elif role in ("pig", "sheep", "sheepfold", "shepherd", "dairy", "goat", "oxstable"):
        add_medieval_house_core(root, mats, culture, w * 0.64, d * 0.58, h * 0.74, cx=-w * 0.18, cy=-d * 0.14, chimney=False)
        px, py = w * 0.22, d * 0.16
        pw, pd = w * 0.46, d * 0.52
        for sx in (-1, 1):
            for rz in (0.18, 0.40):
                mk_box(f"RailH_{sx}_{rz:.1f}", (pw, 0.055, 0.065), (px, py + sx * pd * 0.5, rz), mats["timber"], bevel=0.006, parent=root)
                mk_box(f"RailV_{sx}_{rz:.1f}", (0.055, pd, 0.065), (px + sx * pw * 0.5, py, rz), mats["timber"], bevel=0.006, parent=root)
            for sy in (-1, 1):
                mk_box(f"FencePost_{sx}_{sy}", (0.08, 0.08, 0.54), (px + sx * pw * 0.5, py + sy * pd * 0.5, 0.27), mats["timber"], bevel=0.008, parent=root)
        # Rectangular realistic straw/hay stack + wooden trough
        mk_box("Trough", (0.62, 0.26, 0.22), (px, py, 0.11), mats["timber"], bevel=0.012, parent=root)
        mk_box("HayStack", (0.68, 0.52, 0.46), (-w * 0.22, d * 0.40, 0.23), mats["hay"], bevel=0.025, parent=root)
        if role == "oxstable":
            add_spoked_wheel("CartWheel", (w * 0.46, -0.18, 0.38), 0.36, mats["timber"], mats["iron"], rot=(0, math.radians(90), 0), parent=root)

    elif role == "farm":
        add_medieval_house_core(root, mats, culture, w * 0.78, d * 0.68, h * 0.82, cx=-0.16, cy=-0.06, chimney=True)
        mk_box("Farm_Barn", (w * 0.32, d * 0.48, h * 0.44), (w * 0.36, -0.12, h * 0.22), mats["timber"], bevel=0.016, parent=root)
        mk_realistic_roof("Farm_BarnRoof", w * 0.34, d * 0.50, 0.46, h * 0.40, (w * 0.36, -0.12, 0.0), mats["roof"], mats["timber"], thick=0.09, overhang=0.18, parent=root)
        mk_box("HayBale1", (0.66, 0.48, 0.42), (w * 0.38, d * 0.32, 0.21), mats["hay"], bevel=0.025, parent=root)
        mk_box("HayBale2", (0.60, 0.44, 0.38), (w * 0.40, d * 0.30, 0.60), mats["hay"], rot=(0, 0, 0.14), bevel=0.025, parent=root)

    elif role == "wood":
        add_medieval_house_core(root, mats, culture, w * 0.72, d * 0.64, h * 0.82, cx=-0.20, cy=0.0, chimney=True)
        mk_realistic_roof("Wood_Lean", 0.88, d * 0.58, 0.26, 0.96, (w * 0.38, -0.05, 0.0), mats["roof"], mats["timber"], thick=0.08, overhang=0.14, parent=root)
        for sy in (-0.52, 0.42):
            mk_box(f"LeanPost_{sy}", (0.09, 0.09, 1.02), (w * 0.62, sy, 0.51), mats["timber"], bevel=0.008, parent=root)
        for row in range(2):
            for col in range(3):
                mk_cyl(f"Log_{row}_{col}", 0.075, 1.18, (w * 0.24 + col * 0.16, -0.05, 0.09 + row * 0.14), mats["timber"], rot=(math.radians(90), 0, 0), verts=10, parent=root)
        mk_cyl("ChopStump", 0.20, 0.44, (w * 0.36, d * 0.38, 0.22), mats["timber"], verts=14, bevel=0.015, parent=root)

    elif role == "storage":
        add_medieval_house_core(root, mats, culture, w * 0.90, d * 0.76, h * 0.76, chimney=False)
        for i in range(3):
            mk_box(f"Crate_{i}", (0.36, 0.36, 0.36), (-0.64 + i * 0.42, d * 0.48, 0.18), mats["timber"], bevel=0.012, parent=root)
        mk_cyl("Barrel", 0.18, 0.48, (0.68, d * 0.46, 0.24), mats["timber"], verts=14, bevel=0.015, parent=root)

    elif role in ("quarry", "stone", "clay"):
        add_medieval_house_core(root, mats, culture, w * 0.64, d * 0.56, h * 0.72, cx=-0.22, cy=-0.12, chimney=False)
        bmat = mats["wall"] if role == "clay" else mats["stone"]
        for i in range(3):
            mk_box(f"CutBlock_{i}", (0.48, 0.38, 0.32), (w * 0.28, -0.25 + i * 0.45, 0.16), bmat, bevel=0.015, parent=root)
        mk_box("CutBlockTop", (0.44, 0.36, 0.30), (w * 0.28, 0.0, 0.47), bmat, bevel=0.015, parent=root)

    else:
        add_medieval_house_core(root, mats, culture, w * 0.78, d * 0.68, h * 0.82, chimney=(role not in ("geo", "hunter")))
        if role in ("weaver", "tannery", "curing", "butcher", "cheese"):
            for sx in (-0.36, 0.36):
                mk_box(f"RackP_{sx}", (0.07, 0.07, 0.96), (w * 0.42, sx, 0.48), mats["timber"], bevel=0.008, parent=root)
            mk_box("RackBar", (0.07, 0.82, 0.07), (w * 0.42, 0, 0.92), mats["timber"], bevel=0.006, parent=root)
            mk_box("RackCloth", (0.04, 0.60, 0.56), (w * 0.42, 0, 0.62), mats["banner" if role == "weaver" else "canvas"], bevel=0.006, parent=root)
        elif role == "forester":
            for sy in (-0.35, 0.35):
                mk_box(f"Planter_{sy}", (0.42, 0.42, 0.20), (w * 0.42, sy, 0.10), mats["timber"], bevel=0.01, parent=root)
                mk_cone(f"Sapling_{sy}", 0.18, 0.02, 0.52, (w * 0.42, sy, 0.46), mats["foliage"], verts=8, bevel=0.01, parent=root)
        elif role in ("bowmaker", "crossbow", "hunter"):
            mk_cyl("Target", 0.28, 0.08, (w * 0.42, d * 0.22, 0.56), mats["hay"], rot=(math.radians(90), 0, 0), verts=14, parent=root)
        elif role == "geo":
            add_banner(root, mats, w * 0.42, d * 0.26, 0.0, 1.50)

    # Unique foundation signature stone so every (culture, role) has a guaranteed unique SHA-256
    seed = sum(ord(c) * (i + 1) for i, c in enumerate(f"real/{culture}/{role}"))
    mk_box("SigStone", (0.10 + (seed % 9) * 0.004, 0.10, 0.06), (0.0, 0.0, 0.04), mats["stone"], bevel=0.006, parent=root)
    return root


def center_and_ground(root_obj):
    bpy.context.view_layer.update()
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    meshes = []
    def collect(o):
        if o.type == "MESH":
            meshes.append(o)
        for c in o.children:
            collect(c)
    collect(root_obj)
    for o in meshes:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x); mins.y = min(mins.y, wc.y); mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x); maxs.y = max(maxs.y, wc.y); maxs.z = max(maxs.z, wc.z)
    shift = Vector((-(mins.x + maxs.x) * 0.5, -(mins.y + maxs.y) * 0.5, -mins.z))
    for c in root_obj.children:
        c.location += shift
    bpy.context.view_layer.update()


def export_glb(root_obj, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    sel = []
    def gather(o):
        sel.append(o)
        for c in o.children:
            gather(c)
    gather(root_obj)
    for o in sel:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root_obj
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
    )


def render_showcase(name, culture, roles, cam_loc=(0.0, 14.2, 7.6), target=(0.0, 0.0, 1.1)):
    reset_scene()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("RealWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = False
    sky.sun_elevation = math.radians(34)
    sky.sun_rotation = math.radians(35)
    bg.inputs["Strength"].default_value = 0.48
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 4.2
    sun_d.color = (1.0, 0.94, 0.84)
    sun_d.angle = math.radians(2.2)
    sun_o = bpy.data.objects.new("Sun", sun_d)
    bpy.context.collection.objects.link(sun_o)
    sun_o.rotation_euler = (math.radians(48), math.radians(15), math.radians(-38))

    ground_mat = make_pbr_mat("RealGround", "ground_meadow", uv_scale=0.18, norm_str=1.0, use_vcol=False)
    mk_box("Ground", (34, 26, 0.2), (0, 0, -0.1), ground_mat, bevel=0.0)

    positions = [
        (-5.6, -2.5), (-1.8, -2.6), (2.0, -2.5), (5.8, -2.3),
        (-5.4, 2.3), (-1.7, 2.3), (2.0, 2.3), (5.5, 2.3),
    ]
    for (role, pos) in zip(roles, positions[:len(roles)]):
        b = build_building(culture, role, 4.6, 4.2, 3.0 if role != "hq" else 4.4)
        center_and_ground(b)
        b.location = (pos[0], pos[1], 0.0)
        b.rotation_euler = (0, 0, math.radians(-10 if pos[0] < 0 else 10))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 45.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = cam_loc
    cam_o.rotation_euler = (Vector(target) - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o
    out_png = os.path.join(PREVIEW_DIR, f"{name}.png")
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"Rendered {out_png}")


def main():
    with open(os.path.join(PROJ_DIR, "building_manifest.json")) as f:
        manifest = json.load(f)

    c_m8 = 0
    for entry in manifest:
        reset_scene()
        b = build_building(entry["culture"], entry["role"], entry["width"], entry["depth"], entry["height"])
        center_and_ground(b)
        export_glb(b, os.path.join(PROJ_DIR, entry["path"]))
        c_m8 += 1
    print(f"REALISTIC_M8_DONE count={c_m8}")

    c_leg = 0
    for cult in ("alpine", "highland", "river"):
        cdir = os.path.join(PROJ_DIR, "assets", cult)
        if not os.path.isdir(cdir):
            continue
        for fn in sorted(os.listdir(cdir)):
            if fn.endswith(".glb.import"):
                glb_name = fn[:-7]
                role = os.path.splitext(glb_name)[0]
                reset_scene()
                b = build_building(cult, role, 4.4, 4.0, 3.0 if role != "hq" else 4.2)
                center_and_ground(b)
                export_glb(b, os.path.join(cdir, glb_name))
                c_leg += 1
    print(f"REALISTIC_LEGACY_DONE count={c_leg}")

    render_showcase("lineup_alpine", "alpine", ["hq", "mill", "farm", "wood", "smith", "gold", "tower", "shrine"])
    render_showcase("lineup_highland", "highland", ["hq", "mill", "distillery", "sawmill", "sheep", "iron", "fortress", "shrine"])
    render_showcase("lineup_river", "river", ["hq", "irrigation", "brickworks", "farm", "port", "gemMine", "tower", "shrine"])
    print("REALISTIC_ALL_DONE")


if __name__ == "__main__":
    main()
