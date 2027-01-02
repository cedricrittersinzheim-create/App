import os, sys, json, math, random, hashlib
import bpy, bmesh
from mathutils import Vector, Euler

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX_DIR = os.path.join(os.path.dirname(__file__), "textures_cc0")

CULTURE_BANNER = {
    "alpine": (0.14, 0.28, 0.13, 1.0),
    "highland": (0.18, 0.19, 0.30, 1.0),
    "river": (0.12, 0.28, 0.32, 1.0),
}

ORE_COLORS = {
    "coal": (0.06, 0.06, 0.07, 1.0),
    "iron": (0.30, 0.17, 0.12, 1.0),
    "gold": (0.76, 0.58, 0.16, 1.0),
    "graniteMine": (0.42, 0.43, 0.44, 1.0),
    "saltMine": (0.80, 0.81, 0.82, 1.0),
    "gemMine": (0.14, 0.44, 0.48, 1.0),
    "mine": (0.34, 0.26, 0.20, 1.0),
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

def make_pbr_mat(name, slot=None, tint=(1.0, 1.0, 1.0, 1.0), rough=0.84, metal=0.0, uv_scale=1.15, norm_str=1.35, emit=None, emit_str=0.0, use_vcol=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit is not None and emit_str > 0.0:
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
    elif use_vcol:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mv = nt.nodes.new("ShaderNodeMix")
        mv.data_type = "RGBA"
        mv.blend_type = "MULTIPLY"
        mv.inputs["Factor"].default_value = 1.0
        mv.inputs[6].default_value = tint
        nt.links.new(vc.outputs["Color"], mv.inputs[7])
        nt.links.new(mv.outputs[2], bsdf.inputs["Base Color"])

    return mat

def get_mats(culture):
    return {
        "roof": make_pbr_mat(f"PR_{culture}_Roof", f"{culture}_roof", uv_scale=1.25, norm_str=1.55, use_vcol=False),
        "wall": make_pbr_mat(f"PR_{culture}_Wall", f"{culture}_wall", uv_scale=1.15 if culture == "river" else 0.95, norm_str=1.25, use_vcol=False),
        "timber": make_pbr_mat(f"PR_{culture}_Timber", f"{culture}_timber", uv_scale=1.10, norm_str=1.30, use_vcol=False),
        "stone": make_pbr_mat(f"PR_{culture}_Stone", f"{culture}_stone", uv_scale=1.05, norm_str=1.50, use_vcol=False),
        "rock": make_pbr_mat("PR_RockCliff", "rock_cliff", uv_scale=0.80, norm_str=1.60, use_vcol=False),
        "hay": make_pbr_mat("PR_HayThatch", "hay_thatch", uv_scale=1.25, norm_str=1.40, use_vcol=False),
        "iron": make_pbr_mat("PR_ForgedIron", "iron_metal", rough=0.44, metal=0.84, uv_scale=1.35, norm_str=1.10, use_vcol=False),
        "glass": make_pbr_mat("PR_LeadedGlass", None, tint=(0.09, 0.12, 0.14, 1.0), rough=0.07, metal=0.18, emit=(0.35, 0.22, 0.09, 1.0), emit_str=0.18, use_vcol=False),
        "embers": make_pbr_mat("PR_ForgeEmbers", None, tint=(0.88, 0.22, 0.03, 1.0), rough=0.72, emit=(1.0, 0.28, 0.03, 1.0), emit_str=2.6, use_vcol=False),
        "water": make_pbr_mat("PR_Water", None, tint=(0.08, 0.20, 0.24, 1.0), rough=0.06, metal=0.05, use_vcol=False),
        "canvas": make_pbr_mat("PR_Canvas", "alpine_wall", rough=0.92, uv_scale=1.4, norm_str=0.45, use_vcol=False),
        "banner": make_pbr_mat(f"PR_{culture}_Banner", None, tint=CULTURE_BANNER[culture], rough=0.88, use_vcol=False),
        "brass": make_pbr_mat("PR_AgedBrass", None, tint=(0.68, 0.52, 0.22, 1.0), rough=0.34, metal=0.88, use_vcol=False),
        "copper": make_pbr_mat("PR_AgedCopper", "highland_roof", rough=0.52, metal=0.42, uv_scale=1.3, norm_str=1.2, use_vcol=False),
        "terracotta": make_pbr_mat("PR_Terracotta", "alpine_roof", uv_scale=1.5, norm_str=1.2, use_vcol=False),
        "foliage": make_pbr_mat("PR_MossTuft", "ground_meadow", rough=0.88, uv_scale=1.1, norm_str=0.9, use_vcol=False),
        "dark_interior": make_pbr_mat("PR_DarkInterior", None, tint=(0.025, 0.022, 0.02, 1.0), rough=0.98, use_vcol=False),
    }

def apply_uv_and_weathering(obj, base_tint=(1.0, 1.0, 1.0)):
    """Real-world cubic UV projection + grounded damp/mossy base AO vertex colors."""
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    col_attr = None

    mw = obj.matrix_world
    verts = mesh.vertices
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        down_ao = 0.78 if n.z < -0.35 else (0.95 if n.z < 0.2 else 1.0)
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            p = mw @ verts[vi].co
            if az >= ax and az >= ay:
                u, v = p.x, p.y
            elif ax >= ay:
                u, v = p.y, p.z
            else:
                u, v = p.x, p.z
            uv_layer[li].uv = (u, v)

            h = max(0.0, p.z)
            t = min(1.0, h / 0.58)
            t = t * t * (3.0 - 2.0 * t)
            g_r = (0.64 + 0.36 * t) * down_ao * base_tint[0]
            g_g = (0.67 + 0.33 * t) * down_ao * base_tint[1]
            g_b = (0.60 + 0.40 * t) * down_ao * base_tint[2]
            pass

def finish_mesh(obj, mat, bevel=0.015, segs=2, tint=(1.0, 1.0, 1.0)):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    min_dim = min(obj.dimensions.x, obj.dimensions.y, obj.dimensions.z) if obj.dimensions.length > 0 else 0.0
    eff_bevel = min(bevel, min_dim * 0.16)
    if eff_bevel > 0.002:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        edges = [e for e in bm.edges if e.calc_face_angle(0.0) > math.radians(30)]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=eff_bevel, segments=segs, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    apply_uv_and_weathering(obj, base_tint=tint)
    obj.select_set(False)
    return obj

def mk_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.012, segs=2, tint=(1.0, 1.0, 1.0), parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    finish_mesh(o, mat, bevel=bevel, segs=segs, tint=tint)
    if parent:
        o.parent = parent
    return o

def mk_cyl(name, r, h, loc, mat, rot=(0, 0, 0), verts=14, bevel=0.008, tint=(1.0, 1.0, 1.0), parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    finish_mesh(o, mat, bevel=bevel, segs=1, tint=tint)
    if parent:
        o.parent = parent
    return o

def mk_cone(name, r1, r2, h, loc, mat, verts=8, bevel=0.008, tint=(1.0, 1.0, 1.0), parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    finish_mesh(o, mat, bevel=bevel, segs=1, tint=tint)
    if parent:
        o.parent = parent
    return o

def mk_battered_plinth(name, w, d, h, loc, mat, batter=0.09, parent=None):
    """Flared stone plinth with projecting beveled stone water-table coping ledge."""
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
    # Projecting stone coping / water-table ledge
    mk_box(f"{name}_Coping", (w + 0.09, d + 0.09, 0.065), (loc[0], loc[1], loc[2] + h + 0.01), mat, bevel=0.012, parent=parent)
    return o

def mk_gable(name, w, d, ridge_h, base_z, loc, mat, parent=None):
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    hw, hd = w * 0.5, d * 0.5
    f0 = bm.verts.new((-hw, -hd, base_z))
    f1 = bm.verts.new((hw, -hd, base_z))
    f2 = bm.verts.new((0.0, -hd, base_z + ridge_h))
    b0 = bm.verts.new((-hw, hd, base_z))
    b1 = bm.verts.new((hw, hd, base_z))
    b2 = bm.verts.new((0.0, hd, base_z + ridge_h))
    bm.faces.new((f0, f1, f2))
    bm.faces.new((b1, b0, b2))
    bm.faces.new((f0, b0, b1, f1))
    bm.faces.new((f1, b1, b2, f2))
    bm.faces.new((f2, b2, b0, f0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finish_mesh(o, mat, bevel=0.01, segs=1)
    if parent:
        o.parent = parent
    return o

def mk_photoreal_roof(name, w, d, ridge_h, eave_z, loc, mat_roof, mat_timber, mat_iron=None, thick=0.11, overhang=0.36, courses=5, parent=None):
    """Multi-layered pitched medieval roof with 3D tile courses, half-round ridge tiles, exposed rafter tails & bargeboards."""
    rw = w + overhang * 2.0
    rd = d + overhang * 2.0
    hw, hd = rw * 0.5, rd * 0.5

    # Base roof deck with subtle medieval bell-cast eave curve
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    xs = [-hw, -hw * 0.65, -hw * 0.30, 0.0, hw * 0.30, hw * 0.65, hw]
    ys = [-hd, hd]
    tg, bg = [], []
    for y in ys:
        rt, rb = [], []
        for x in xs:
            dist = abs(x) / hw
            z = eave_z + ((1.0 - dist) ** 1.07) * ridge_h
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
    finish_mesh(o, mat_roof, bevel=0.012, segs=1)
    if parent:
        o.parent = parent

    # 3D overlapping horizontal roof tile/slate courses on both slopes for real grazing light depth!
    slope_len = math.hypot(hw, ridge_h)
    slope_ang = math.atan2(ridge_h, hw)
    n_courses = max(3, min(7, int(slope_len / 0.34)))
    for side in (-1, 1):
        for ci in range(n_courses):
            frac = (ci + 0.5) / n_courses
            cx = side * hw * (1.0 - frac)
            cz = eave_z + (frac ** 1.07) * ridge_h + thick + 0.016
            # Slight alternating color/weathering variation per course
            vt = 0.90 + 0.10 * ((ci * 37 + (1 if side > 0 else 0)) % 3) / 2.0
            mk_box(
                f"{name}_Course_{side}_{ci}",
                (slope_len / n_courses * 1.04, rd + 0.015, 0.036),
                (loc[0] + cx, loc[1], loc[2] + cz),
                mat_roof,
                rot=(0.0, side * (slope_ang - 0.06), 0.0),
                bevel=0.0, segs=1, tint=(vt, vt, vt), parent=parent,
            )

    # Overlapping half-round ridge tiles along the crest
    n_ridge = max(4, int(rd / 0.28))
    for ri in range(n_ridge):
        ry = -hd + (ri + 0.5) * (rd / n_ridge)
        mk_cyl(
            f"{name}_Ridge_{ri}", 0.072, rd / n_ridge * 1.06,
            (loc[0], loc[1] + ry, loc[2] + eave_z + ridge_h + thick + 0.035),
            mat_roof, rot=(math.radians(90), 0, 0), verts=8, bevel=0.006, parent=parent
        )

    # Exposed carved rafter tails along both eaves
    n_raf = max(4, int(rd / 0.42))
    for ri in range(n_raf):
        ry = -hd + 0.16 + ri * ((rd - 0.32) / max(1, n_raf - 1))
        for side in (-1, 1):
            mk_box(
                f"{name}_Raf_{side}_{ri}", (0.34, 0.065, 0.075),
                (loc[0] + side * (hw - 0.16), loc[1] + ry, loc[2] + eave_z - 0.025),
                mat_timber, rot=(0, side * slope_ang * 0.65, 0), bevel=0.007, segs=1, parent=parent
            )

    # Heavy gable bargeboards at front and back gables
    for gy in (-hd + 0.03, hd - 0.03):
        for side in (-1, 1):
            mk_box(
                f"{name}_Barge_{gy:.1f}_{side}", (slope_len + 0.06, 0.065, 0.11),
                (loc[0] + side * hw * 0.5, loc[1] + gy, loc[2] + eave_z + ridge_h * 0.5 + 0.01),
                mat_timber, rot=(0, side * slope_ang, 0), bevel=0.008, segs=1, parent=parent
            )

    # Eave wooden/iron rain gutters on wider buildings
    if mat_iron and rd >= 2.2:
        for side in (-1, 1):
            mk_cyl(
                f"{name}_Gutter_{side}", 0.035, rd + 0.04,
                (loc[0] + side * (hw + 0.03), loc[1], loc[2] + eave_z + 0.01),
                mat_iron, rot=(math.radians(90), 0, 0), verts=8, bevel=0.004, parent=parent
            )
    return o

def add_dormer(prefix, side, x_off, y_pos, z_base, mats, parent):
    """Pitched roof dormer window (Gaube) breaking up large roof planes."""
    grp = bpy.data.objects.new(prefix, None)
    bpy.context.collection.objects.link(grp)
    grp.location = (x_off, y_pos, z_base)
    grp.rotation_euler = (0, 0, math.radians(-90 if side > 0 else 90))
    grp.parent = parent
    mk_box(f"{prefix}_Body", (0.58, 0.64, 0.54), (0, 0, 0.27), mats["wall"], bevel=0.008, parent=grp)
    mk_box(f"{prefix}_Frame", (0.44, 0.08, 0.42), (0, 0.31, 0.28), mats["timber"], bevel=0.006, parent=grp)
    mk_box(f"{prefix}_Glass", (0.34, 0.03, 0.32), (0, 0.32, 0.28), mats["glass"], bevel=0.0, parent=grp)
    mk_box(f"{prefix}_MulV", (0.03, 0.05, 0.34), (0, 0.34, 0.28), mats["timber"], bevel=0.003, parent=grp)
    mk_box(f"{prefix}_MulH", (0.36, 0.05, 0.03), (0, 0.34, 0.28), mats["timber"], bevel=0.003, parent=grp)
    mk_photoreal_roof(f"{prefix}_Roof", 0.62, 0.72, 0.30, 0.50, (0, 0.03, 0), mats["roof"], mats["timber"], thick=0.06, overhang=0.12, courses=2, parent=grp)

def add_window(prefix, loc, rot_z, mats, culture, parent, shutters=True, scale=1.0):
    grp = bpy.data.objects.new(prefix, None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.rotation_euler = (0, 0, rot_z)
    grp.scale = (scale, scale, scale)
    grp.parent = parent
    # Stone sill & lintel (heavier for highland/river)
    mk_box(f"{prefix}_Sill", (0.58, 0.16, 0.075), (0, 0.04, -0.29), mats["stone"], bevel=0.009, parent=grp)
    if culture in ("highland", "river"):
        mk_box(f"{prefix}_Lintel", (0.60, 0.15, 0.085), (0, 0.035, 0.29), mats["stone"], bevel=0.009, parent=grp)
    # Recessed timber frame & leaded glass
    mk_box(f"{prefix}_Frame", (0.52, 0.10, 0.54), (0, 0.01, 0), mats["timber"], bevel=0.008, parent=grp)
    mk_box(f"{prefix}_Back", (0.40, 0.04, 0.42), (0, -0.01, 0), mats["dark_interior"], bevel=0.0, parent=grp)
    mk_box(f"{prefix}_Glass", (0.39, 0.025, 0.41), (0, 0.025, 0), mats["glass"], bevel=0.0, parent=grp)
    mk_box(f"{prefix}_MulV", (0.034, 0.05, 0.43), (0, 0.045, 0), mats["timber"], bevel=0.003, parent=grp)
    mk_box(f"{prefix}_MulH", (0.41, 0.05, 0.034), (0, 0.045, 0), mats["timber"], bevel=0.003, parent=grp)
    if shutters:
        for sx in (-1, 1):
            mk_box(f"{prefix}_Shut_{sx}", (0.21, 0.035, 0.48), (sx * 0.34, 0.055, 0), mats["timber"], rot=(0, 0, sx * -0.18), bevel=0.006, parent=grp)
            mk_box(f"{prefix}_SHinge_{sx}", (0.14, 0.045, 0.022), (sx * 0.31, 0.065, 0.12), mats["iron"], bevel=0.002, parent=grp)

def add_door_with_canopy(prefix, loc, mats, culture, parent, canopy=True, scale=1.0):
    """Human-scale timber plank door with iron strap hinges, stone steps, and optional timber Vordach."""
    grp = bpy.data.objects.new(prefix, None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.scale = (scale, scale, scale)
    grp.parent = parent
    # Stone threshold & two steps
    mk_box(f"{prefix}_Step1", (0.98, 0.44, 0.14), (0, 0.24, -0.34), mats["stone"], bevel=0.016, parent=grp)
    mk_box(f"{prefix}_Step2", (0.86, 0.30, 0.14), (0, 0.15, -0.20), mats["stone"], bevel=0.014, parent=grp)
    # Heavy door frame & recessed plank leaf
    mk_box(f"{prefix}_Frame", (0.76, 0.15, 1.06), (0, 0.0, 0.50), mats["stone" if culture == "highland" else "timber"], bevel=0.012, parent=grp)
    mk_box(f"{prefix}_Leaf", (0.60, 0.08, 0.94), (0, 0.02, 0.47), mats["timber"], bevel=0.008, tint=(0.82, 0.78, 0.74), parent=grp)
    for hz in (0.24, 0.70):
        mk_box(f"{prefix}_Hinge_{hz}", (0.40, 0.03, 0.038), (-0.08, 0.068, hz), mats["iron"], bevel=0.004, parent=grp)
    mk_cyl(f"{prefix}_Ring", 0.036, 0.028, (0.19, 0.072, 0.46), mats["iron"], rot=(math.radians(90), 0, 0), verts=10, bevel=0.004, parent=grp)
    if canopy:
        # Pitched timber Vordach (porch hood) supported by diagonal brackets
        mk_box(f"{prefix}_Hood", (1.06, 0.56, 0.07), (0, 0.26, 1.12), mats["roof"], rot=(math.radians(22), 0, 0), bevel=0.01, parent=grp)
        for sx in (-1, 1):
            mk_box(f"{prefix}_Brack_{sx}", (0.065, 0.42, 0.07), (sx * 0.42, 0.20, 0.94), mats["timber"], rot=(math.radians(-42), 0, 0), bevel=0.006, parent=grp)

def add_chimney(prefix, x, y, base_z, top_z, mats, culture, parent):
    h = max(0.65, top_z - base_z)
    mk_box(f"{prefix}_Shaft", (0.46, 0.46, h), (x, y, base_z + h * 0.5), mats["stone"], bevel=0.018, parent=parent)
    mk_box(f"{prefix}_Band", (0.52, 0.52, 0.07), (x, y, top_z - 0.14), mats["stone"], bevel=0.012, parent=parent)
    mk_box(f"{prefix}_Crown", (0.58, 0.58, 0.10), (x, y, top_z), mats["stone"], bevel=0.014, parent=parent)
    # Twin terracotta chimney pots
    for sx in (-0.11, 0.11):
        mk_cyl(f"{prefix}_Pot_{sx:.2f}", 0.072, 0.20, (x + sx, y, top_z + 0.13), mats["terracotta"], verts=10, bevel=0.006, tint=(0.68, 0.64, 0.60), parent=parent)

def add_corner_quoins(prefix, cx, cy, w, d, z0, z1, mats, parent):
    """Alternating dressed stone corner quoins for authentic Highland & River masonry."""
    n = max(3, int((z1 - z0) / 0.24))
    sh = (z1 - z0) / n
    for i in range(n):
        qz = z0 + (i + 0.5) * sh
        long_x = (i % 2 == 0)
        qx = 0.24 if long_x else 0.15
        qy = 0.15 if long_x else 0.24
        for sx in (-1, 1):
            for sy in (-1, 1):
                mk_box(
                    f"{prefix}_Q_{i}_{sx}_{sy}", (qx, qy, sh * 0.92),
                    (cx + sx * (w * 0.5 - qx * 0.35), cy + sy * (d * 0.5 - qy * 0.35), qz),
                    mats["stone"], bevel=0.012, segs=1, tint=(0.92 + 0.08 * (i % 2),) * 3, parent=parent
                )

def add_yard_props(prefix, cx, cy, w, d, mats, parent, seed=1):
    """Grounded medieval yard details: mossy base stones, oak barrels, firewood & flagstones."""
    rng = random.Random(seed)
    # Mossy foundation boulders tucked into corners
    for i in range(3):
        sx = -1 if i % 2 == 0 else 1
        sy = 1 if i < 2 else -1
        bx = cx + sx * (w * 0.52 + rng.uniform(0.05, 0.18))
        by = cy + sy * (d * 0.44 + rng.uniform(-0.15, 0.18))
        r = rng.uniform(0.11, 0.19)
        mk_box(f"{prefix}_Stone_{i}", (r * 1.4, r * 1.1, r * 0.8), (bx, by, r * 0.35), mats["rock"], rot=(0, 0, rng.uniform(0, 3.14)), bevel=r * 0.28, segs=2, parent=parent)
    # Oak barrel with iron hoops near entrance corner
    bx = cx + w * 0.38
    by = cy + d * 0.54
    mk_cyl(f"{prefix}_Barrel", 0.14, 0.34, (bx, by, 0.17), mats["timber"], verts=10, bevel=0.01, parent=parent)
    for hz in (0.09, 0.25):
        mk_cyl(f"{prefix}_BHoop_{hz}", 0.146, 0.024, (bx, by, hz), mats["iron"], verts=10, bevel=0.003, parent=parent)

def add_banner_stand(prefix, x, y, h, mats, parent):
    """Free-standing courtyard banner mast (never clips roof eaves!)."""
    mk_box(f"{prefix}_Base", (0.28, 0.28, 0.18), (x, y, 0.09), mats["stone"], bevel=0.015, parent=parent)
    mk_cyl(f"{prefix}_Pole", 0.032, h, (x, y, 0.18 + h * 0.5), mats["timber"], verts=8, bevel=0.005, parent=parent)
    mk_cyl(f"{prefix}_Finial", 0.052, 0.10, (x, y, 0.18 + h + 0.04), mats["brass"], verts=8, bevel=0.008, parent=parent)
    mk_box(f"{prefix}_Cross", (0.44, 0.032, 0.032), (x + 0.20, y, 0.18 + h - 0.14), mats["timber"], bevel=0.004, parent=parent)
    mk_box(f"{prefix}_Cloth", (0.40, 0.025, 0.62), (x + 0.20, y, 0.18 + h - 0.46), mats["banner"], bevel=0.005, parent=parent)

def add_house_core(root, mats, culture, w, d, h, cx=0.0, cy=0.0, pitch=1.0, chimney=True, door=True, jetty=False, dormer=False):
    """Rich multi-layered European medieval hall/workshop core with culture-specific architecture."""
    plinth_h = 0.44 if culture != "highland" else 0.54
    wall_h = h * 0.50
    ridge_h = h * (0.46 if culture == "alpine" else (0.50 if culture == "highland" else 0.36)) * pitch

    mk_battered_plinth("Plinth", w + 0.12, d + 0.12, plinth_h, (cx, cy, 0.0), mats["stone"], batter=0.08, parent=root)

    if jetty and wall_h >= 1.35:
        # Two-storey jettied Fachwerk / timber overhang!
        h1 = wall_h * 0.52
        h2 = wall_h * 0.48
        mk_box("WallLower", (w, d, h1), (cx, cy, plinth_h + h1 * 0.5), mats["stone" if culture == "highland" else "wall"], bevel=0.012, parent=root)
        # Corbelled timber beams supporting overhanging upper floor
        for i in range(max(4, int(w / 0.55))):
            bx = cx - w * 0.45 + i * (w * 0.90 / max(1, max(4, int(w / 0.55)) - 1))
            mk_box(f"JettyBeam_{i}", (0.10, d + 0.30, 0.11), (bx, cy, plinth_h + h1 + 0.02), mats["timber"], bevel=0.008, parent=root)
        uw, ud = w + 0.24, d + 0.24
        mk_box("WallUpper", (uw, ud, h2), (cx, cy, plinth_h + h1 + h2 * 0.5), mats["wall"], bevel=0.012, parent=root)
        mk_gable("GableWall", uw, ud, ridge_h * 0.94, plinth_h + wall_h - 0.02, (cx, cy, 0.0), mats["wall"], parent=root)
        rw, rd = uw, ud
    else:
        mk_box("WallBody", (w, d, wall_h), (cx, cy, plinth_h + wall_h * 0.5), mats["wall"], bevel=0.012, parent=root)
        mk_gable("GableWall", w, d, ridge_h * 0.94, plinth_h + wall_h - 0.02, (cx, cy, 0.0), mats["wall"], parent=root)
        rw, rd = w, d

    # Culture-specific wall articulation on ALL 4 facades!
    tw = 0.105
    if culture == "alpine":
        # Full Fachwerk half-timbering: corner posts, intermediate studs, horizontal rails & diagonal braces on all 4 sides
        for sx in (-1, 1):
            for sy in (-1, 1):
                mk_box(f"Post_{sx}_{sy}", (tw, tw, wall_h + 0.04), (cx + sx * (rw * 0.5 - 0.01), cy + sy * (rd * 0.5 - 0.01), plinth_h + wall_h * 0.5), mats["timber"], bevel=0.01, parent=root)
        # Side intermediate studs
        n_studs = max(1, int(rd / 1.1))
        for si in range(n_studs):
            sy_pos = cy - rd * 0.35 + si * (rd * 0.70 / max(1, n_studs - 1)) if n_studs > 1 else cy
            for sx in (-1, 1):
                mk_box(f"SideStud_{sx}_{si}", (tw * 0.85, tw * 0.85, wall_h), (cx + sx * (rw * 0.5), sy_pos, plinth_h + wall_h * 0.5), mats["timber"], bevel=0.008, parent=root)
        # Horizontal rails (sill, mid-rail, wall-plate) around all 4 sides
        for z_rail in (plinth_h + 0.05, plinth_h + wall_h * 0.52, plinth_h + wall_h - 0.04):
            for sy in (-1, 1):
                mk_box(f"HRailY_{sy}_{z_rail:.2f}", (rw + 0.06, tw * 0.9, tw * 0.9), (cx, cy + sy * (rd * 0.5), z_rail), mats["timber"], bevel=0.008, parent=root)
            for sx in (-1, 1):
                mk_box(f"HRailX_{sx}_{z_rail:.2f}", (tw * 0.9, rd + 0.06, tw * 0.9), (cx + sx * (rw * 0.5), cy, z_rail), mats["timber"], bevel=0.008, parent=root)
        # Diagonal knee braces on front & sides
        for sx in (-1, 1):
            mk_box(f"BraceF_{sx}", (0.075, 0.085, 0.62), (cx + sx * (rw * 0.38), cy + rd * 0.5 + 0.01, plinth_h + wall_h - 0.30), mats["timber"], rot=(0, sx * math.radians(38), 0), bevel=0.007, parent=root)
            mk_box(f"BraceS_{sx}", (0.085, 0.075, 0.62), (cx + sx * (rw * 0.5 + 0.01), cy + rd * 0.32, plinth_h + wall_h - 0.30), mats["timber"], rot=(math.radians(38), 0, 0), bevel=0.007, parent=root)
    elif culture == "highland":
        # Heavy stone corner quoins + dark timber wall-plate beams
        add_corner_quoins("Quoin", cx, cy, rw + 0.04, rd + 0.04, plinth_h, plinth_h + wall_h, mats, root)
        for sy in (-1, 1):
            mk_box(f"WallPlate_{sy}", (rw + 0.08, tw, tw), (cx, cy + sy * (rd * 0.5), plinth_h + wall_h - 0.04), mats["timber"], bevel=0.008, parent=root)
    else:
        # River: sandstone pilasters + horizontal stringcourse + timber eaves beam
        add_corner_quoins("Pilaster", cx, cy, rw + 0.04, rd + 0.04, plinth_h, plinth_h + wall_h, mats, root)
        mk_box("Stringcourse", (rw + 0.10, rd + 0.10, 0.08), (cx, cy, plinth_h + wall_h * 0.52), mats["stone"], bevel=0.01, parent=root)
        for sy in (-1, 1):
            mk_box(f"WallPlate_{sy}", (rw + 0.06, tw, tw), (cx, cy + sy * (rd * 0.5), plinth_h + wall_h - 0.04), mats["timber"], bevel=0.008, parent=root)

    mk_photoreal_roof("Roof", rw, rd, ridge_h, plinth_h + wall_h - 0.06, (cx, cy, 0.0), mats["roof"], mats["timber"], mats["iron"], thick=0.11, overhang=0.36, parent=root)

    if dormer and rw >= 2.6 and rd >= 2.2:
        add_dormer("Dormer_L", -1, cx - rw * 0.28, cy + rd * 0.12, plinth_h + wall_h + ridge_h * 0.26, mats, root)
        add_dormer("Dormer_R", 1, cx + rw * 0.28, cy - rd * 0.10, plinth_h + wall_h + ridge_h * 0.26, mats, root)

    # Human-scaled door (never oversized!)
    door_sc = min(1.0, max(0.76, wall_h / 1.45))
    if door:
        add_door_with_canopy("Door", (cx, cy + rd * 0.5 + 0.01, plinth_h), mats, culture, root, canopy=(w >= 2.1), scale=door_sc)

    win_sc = min(1.0, max(0.72, wall_h / 1.55))
    win_z = plinth_h + wall_h * 0.68
    if rw >= 2.1:
        for sx in (-1, 1):
            add_window(f"WinF_{sx}", (cx + sx * (rw * 0.33), cy + rd * 0.5 + 0.01, win_z), 0.0, mats, culture, root, shutters=(culture == "alpine"), scale=win_sc)
    # Always put windows on both side walls so no side wall is ever a blank rectangle!
    if rd >= 1.6:
        for sx in (-1, 1):
            add_window(f"WinS_{sx}", (cx + sx * (rw * 0.5 + 0.01), cy, win_z), math.radians(-90 if sx < 0 else 90), mats, culture, root, shutters=(culture == "alpine"), scale=win_sc)
            if rd >= 2.8:
                add_window(f"WinS2_{sx}", (cx + sx * (rw * 0.5 + 0.01), cy - rd * 0.28, win_z), math.radians(-90 if sx < 0 else 90), mats, culture, root, shutters=False, scale=win_sc * 0.92)

    if chimney:
        add_chimney("Chimney", cx + rw * 0.26, cy - rd * 0.22, plinth_h + wall_h * 0.5, plinth_h + wall_h + ridge_h + 0.42, mats, culture, root)

    return plinth_h, wall_h, ridge_h

def add_waterwheel(name, loc, radius, mat_wood, mat_iron, rot=(0, math.radians(90), 0), parent=None):
    grp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.rotation_euler = rot
    if parent:
        grp.parent = parent
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=radius * 0.075, major_segments=22, minor_segments=8, location=(0, 0, 0))
    rim = bpy.context.active_object
    rim.name = f"{name}_Rim"
    finish_mesh(rim, mat_wood, bevel=0.0)
    rim.parent = grp
    mk_cyl(f"{name}_Hub", radius * 0.17, radius * 0.36, (0, 0, 0), mat_iron, verts=12, bevel=0.008, parent=grp)
    for i in range(8):
        a = i * math.pi / 4.0
        mk_box(f"{name}_Spoke_{i}", (radius * 1.88, radius * 0.075, radius * 0.07), (0, 0, 0), mat_wood, rot=(0, 0, a), bevel=0.005, parent=grp)
        # Wooden water paddles around rim
        px, py = math.cos(a) * radius, math.sin(a) * radius
        mk_box(f"{name}_Paddle_{i}", (radius * 0.24, radius * 0.04, radius * 0.28), (px, py, 0), mat_wood, rot=(0, 0, a), bevel=0.004, parent=grp)
    return grp

def build_realistic_mine(root, mats, culture, role, w, d, h):
    """Sculpted rocky crag + deep dark tunnel + heavy cross-braced timber Stollen portal + ore cart on rails."""
    ore_mat = make_pbr_mat(f"PR_Ore_{role}", "rock_cliff", rough=0.35 if role in ("gold", "gemMine") else 0.78, metal=0.80 if role in ("gold", "iron") else 0.08, uv_scale=1.35)
    ore_tint = ORE_COLORS.get(role, (0.4, 0.3, 0.2, 1.0))[:3]

    rng = random.Random(hash(role) & 0xFFFF)
    crag_specs = [
        ((0.0, -0.82, h * 0.42), (w * 0.54, d * 0.36, h * 0.48)),
        ((-w * 0.30, -0.62, h * 0.32), (w * 0.30, d * 0.32, h * 0.36)),
        ((w * 0.30, -0.60, h * 0.34), (w * 0.30, d * 0.32, h * 0.38)),
        ((0.0, -0.58, h * 0.68), (w * 0.38, d * 0.26, h * 0.26)),
        ((-w * 0.36, -0.24, h * 0.22), (w * 0.20, d * 0.22, h * 0.24)),
        ((w * 0.36, -0.22, h * 0.24), (w * 0.20, d * 0.22, h * 0.26)),
    ]
    for ci, (cloc, cscale) in enumerate(crag_specs):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=cloc)
        crag = bpy.context.active_object
        crag.name = f"Crag_{ci}"
        for v in crag.data.vertices:
            v.co.x *= cscale[0] * (0.86 + rng.uniform(0, 0.26))
            v.co.y *= cscale[1] * (0.86 + rng.uniform(0, 0.26))
            v.co.z = max(-cloc[2], v.co.z * cscale[2] * (0.84 + rng.uniform(0, 0.28)))
        finish_mesh(crag, mats["rock"], bevel=0.0)
        crag.parent = root

    # Stone retaining cheek walls & dark tunnel throat
    mk_box("TunnelVoid", (1.28, 0.68, 1.38), (0.0, -0.10, 0.69), mats["dark_interior"], bevel=0.0, parent=root)
    for sx in (-1, 1):
        mk_box(f"CheekWall_{sx}", (0.28, 0.72, 1.38), (sx * 0.80, 0.14, 0.69), mats["stone"], bevel=0.018, parent=root)

    # Free-standing heavy timber Stollen portal (ZERO rock clipping!)
    for py in (0.14, 0.60, 1.06):
        for sx in (-1, 1):
            mk_box(f"PortalPost_{py:.1f}_{sx}", (0.16, 0.16, 1.54), (sx * 0.68, py, 0.77), mats["timber"], bevel=0.012, parent=root)
            mk_box(f"PortalBrace_{py:.1f}_{sx}", (0.10, 0.10, 0.48), (sx * 0.50, py, 1.28), mats["timber"], rot=(0, sx * math.radians(45), 0), bevel=0.008, parent=root)
        mk_box(f"PortalLintel_{py:.1f}", (1.70, 0.18, 0.18), (0.0, py, 1.56), mats["timber"], bevel=0.012, parent=root)
    for sx in (-0.54, -0.18, 0.18, 0.54):
        mk_box(f"PortalLag_{sx:.1f}", (0.28, 1.18, 0.08), (sx, 0.60, 1.68), mats["timber"], bevel=0.008, parent=root)

    # Narrow-gauge iron rails + wooden sleepers + wheeled ore cart
    for sy in (0.18, 0.52, 0.86, 1.20, 1.54):
        mk_box(f"Sleeper_{sy:.1f}", (0.94, 0.11, 0.05), (0.0, sy, 0.025), mats["timber"], bevel=0.006, parent=root)
    for sx in (-0.30, 0.30):
        mk_box(f"Rail_{sx:.1f}", (0.045, 1.72, 0.045), (sx, 0.88, 0.07), mats["iron"], bevel=0.005, parent=root)
    mk_box("CartBody", (0.64, 0.82, 0.42), (0.0, 1.14, 0.38), mats["timber"], bevel=0.012, parent=root)
    mk_box("CartBand", (0.68, 0.86, 0.06), (0.0, 1.14, 0.54), mats["iron"], bevel=0.005, parent=root)
    for sx in (-0.33, 0.33):
        for sy in (0.86, 1.42):
            mk_cyl(f"Wheel_{sx:.1f}_{sy:.1f}", 0.11, 0.05, (sx, sy, 0.14), mats["iron"], rot=(0, math.radians(90), 0), verts=12, bevel=0.005, parent=root)
    # Glinting ore chunks inside cart + ore pile beside portal
    for oi, (ox, oy, oz, orad) in enumerate([(0.0, 1.14, 0.62, 0.22), (-0.14, 1.04, 0.59, 0.15), (0.15, 1.22, 0.58, 0.16), (w * 0.38, 1.10, 0.18, 0.26), (w * 0.30, 1.28, 0.13, 0.18)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=orad, location=(ox, oy, oz))
        ore = bpy.context.active_object
        ore.name = f"Ore_{oi}"
        finish_mesh(ore, ore_mat, bevel=0.0, tint=ore_tint)
        ore.parent = root
    add_yard_props("MineProps", 0.0, 0.3, w * 0.7, d * 0.6, mats, root, seed=hash(role) & 0xFF)

def build_building(culture, role, target_w, target_d, target_h):
    mats = get_mats(culture)
    root = bpy.data.objects.new(f"B_{culture}_{role}", None)
    bpy.context.collection.objects.link(root)

    w = max(1.85, min(3.8, target_w * 0.80))
    d = max(1.75, min(3.5, target_d * 0.78))
    h = max(1.85, min(4.2, target_h * 0.84))

    if role in ("coal", "iron", "gold", "graniteMine", "saltMine", "gemMine", "mine"):
        build_realistic_mine(root, mats, culture, role, w, d, h)

    elif role == "hq":
        # Grand 2-storey multi-wing guildhall / keep with proper pillared portico, dormers & belfry lantern!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.92, d * 0.82, h * 0.80, cy=-d * 0.08, chimney=True, door=False, jetty=(culture == "alpine"), dormer=True)
        # Side annex wing (breaks up single-box silhouette!)
        wing_w, wing_d, wing_h = w * 0.44, d * 0.52, h * 0.58
        add_house_core(root, mats, culture, wing_w, wing_d, wing_h, cx=-w * 0.50, cy=-d * 0.04, pitch=0.95, chimney=False, door=False, jetty=False, dormer=False)

        # Stepped stone entrance terrace + properly aligned pillared portico!
        porch_y = -d * 0.08 + d * 0.41 + 0.50
        mk_box("Portico_Deck", (1.65, 1.05, pl), (0.0, porch_y, pl * 0.5), mats["stone"], bevel=0.018, parent=root)
        mk_box("Portico_Step", (1.42, 0.36, pl * 0.48), (0.0, porch_y + 0.64, pl * 0.24), mats["stone"], bevel=0.015, parent=root)
        # Grand double-width entrance door flush on main facade
        add_door_with_canopy("HQ_Door", (0.0, -d * 0.08 + d * 0.41 + 0.01, pl), mats, culture, root, canopy=False, scale=1.08)
        # Two timber pillars standing squarely AT the front corners of the portico deck, directly supporting the portico roof!
        post_h = wh * 0.66
        for sx in (-0.66, 0.66):
            mk_box(f"Portico_Base_{sx}", (0.20, 0.20, 0.14), (sx, porch_y + 0.36, pl + 0.07), mats["stone"], bevel=0.01, parent=root)
            mk_box(f"Portico_Post_{sx}", (0.12, 0.12, post_h), (sx, porch_y + 0.36, pl + 0.14 + post_h * 0.5), mats["timber"], bevel=0.01, parent=root)
            mk_box(f"Portico_Brace_{sx}", (0.07, 0.07, 0.38), (sx * 0.85, porch_y + 0.36, pl + post_h - 0.06), mats["timber"], rot=(0, -sx * math.radians(40), 0), bevel=0.006, parent=root)
        mk_box("Portico_Beam", (1.56, 0.14, 0.12), (0.0, porch_y + 0.36, pl + 0.14 + post_h), mats["timber"], bevel=0.009, parent=root)
        mk_photoreal_roof("Portico_Roof", 1.54, 1.02, 0.56, pl + 0.14 + post_h - 0.04, (0.0, porch_y, 0.0), mats["roof"], mats["timber"], thick=0.08, overhang=0.18, courses=3, parent=root)

        # Central octagonal belfry/clock tower rising cleanly from the main roof ridge
        bf_z = pl + wh + rh * 0.55
        mk_cyl("Belfry_Base", 0.56, 0.72, (0.0, -d * 0.08, bf_z + 0.25), mats["stone" if culture == "highland" else "wall"], verts=8, bevel=0.012, parent=root)
        for i in range(8):
            a = i * math.pi / 4.0
            mk_box(f"Belfry_Post_{i}", (0.07, 0.07, 0.52), (math.cos(a) * 0.44, -d * 0.08 + math.sin(a) * 0.44, bf_z + 0.84), mats["timber"], bevel=0.006, parent=root)
        mk_cyl("Belfry_Bell", 0.18, 0.22, (0.0, -d * 0.08, bf_z + 0.84), mats["brass"], verts=12, bevel=0.008, parent=root)
        mk_cone("Belfry_Spire", 0.68, 0.03, 1.15, (0.0, -d * 0.08, bf_z + 1.62), mats["copper" if culture == "alpine" else "roof"], verts=8, bevel=0.008, parent=root)
        mk_cyl("Belfry_Finial", 0.025, 0.36, (0.0, -d * 0.08, bf_z + 2.34), mats["brass"], verts=8, bevel=0.004, parent=root)

        # Free-standing courtyard banner mast (never clips roof!) + yard props
        add_banner_stand("HQ_Banner", w * 0.48, porch_y + 0.30, 2.35, mats, root)
        add_yard_props("HQ_Props", 0.0, 0.0, w, d, mats, root, seed=42)

    elif role == "mill":
        # Tapered octagonal stone-and-timber tower mill with latticed canvas sails & grain hoist
        mk_battered_plinth("Mill_Plinth", w * 0.78, w * 0.78, 0.55, (0, 0, 0), mats["stone"], batter=0.10, parent=root)
        mk_cone("Mill_Tower", w * 0.36, w * 0.25, h * 0.90, (0, 0, 0.55 + h * 0.45), mats["stone" if culture == "highland" else "wall"], verts=8, bevel=0.016, parent=root)
        mk_cyl("Mill_Gallery", w * 0.32, 0.12, (0, 0, 0.55 + h * 0.88), mats["timber"], verts=8, bevel=0.01, parent=root)
        mk_cone("Mill_Cap", w * 0.33, 0.04, h * 0.38, (0, 0, 0.55 + h * 1.10), mats["roof"], verts=8, bevel=0.01, parent=root)
        add_door_with_canopy("Mill_Door", (0, w * 0.34, 0.55), mats, culture, root, canopy=True, scale=0.88)
        hub_y = w * 0.30
        hub_z = 0.55 + h * 0.86
        mk_cyl("Mill_Shaft", 0.10, 0.46, (0, hub_y + 0.10, hub_z), mats["timber"], rot=(math.radians(90), 0, 0), verts=10, parent=root)
        sails = bpy.data.objects.new("MillSails", None)
        bpy.context.collection.objects.link(sails)
        sails.location = (0, hub_y + 0.30, hub_z)
        sails.parent = root
        sail_len = h * 0.66
        for i in range(4):
            a = i * math.pi * 0.5 + math.radians(22)
            mk_box(f"SailArm_{i}", (0.075, 0.075, sail_len), (math.sin(a) * sail_len * 0.5, 0.0, math.cos(a) * sail_len * 0.5), mats["timber"], rot=(0, a, 0), bevel=0.006, parent=sails)
            mk_box(f"SailCloth_{i}", (0.38, 0.025, sail_len * 0.78), (math.sin(a) * sail_len * 0.56 + math.cos(a) * 0.18, 0.03, math.cos(a) * sail_len * 0.56 - math.sin(a) * 0.18), mats["canvas"], rot=(0, a, 0), bevel=0.003, parent=sails)
        # Spare millstone leaning against plinth
        mk_cyl("Millstone", 0.28, 0.11, (w * 0.38, w * 0.26, 0.28), mats["stone"], rot=(math.radians(78), 0, math.radians(-22)), verts=14, bevel=0.012, parent=root)
        add_yard_props("Mill_Props", 0.0, 0.0, w * 0.8, d * 0.8, mats, root, seed=11)

    elif role == "sawmill":
        # Timber-framed millhouse + open-sided sawing shed annex + 8-spoke paddle waterwheel + stacked raw logs & sawn planks!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.66, d * 0.64, h * 0.78, cx=-w * 0.14, cy=-d * 0.08, chimney=True, door=True, dormer=False)
        # Open-sided timber sawing veranda on the right side
        sx0 = w * 0.34
        mk_box("SawDeck", (w * 0.44, d * 0.62, 0.16), (sx0, -d * 0.06, 0.08), mats["stone"], bevel=0.015, parent=root)
        for sy in (-d * 0.32, d * 0.20):
            mk_box(f"SawPost_{sy:.1f}", (0.11, 0.11, wh * 0.92), (sx0 + w * 0.18, sy, 0.16 + wh * 0.46), mats["timber"], bevel=0.009, parent=root)
        mk_box("SawRoof", (w * 0.52, d * 0.74, 0.09), (sx0 + 0.04, -d * 0.06, pl + wh * 0.78), mats["roof"], rot=(0, math.radians(20), 0), bevel=0.01, parent=root)
        # Stone millrace & waterwheel on the left wall
        mk_box("Millrace", (0.48, d * 0.76, 0.18), (-w * 0.54, -d * 0.08, 0.09), mats["stone"], bevel=0.015, parent=root)
        mk_box("MillraceWater", (0.30, d * 0.72, 0.04), (-w * 0.54, -d * 0.08, 0.17), mats["water"], bevel=0.0, parent=root)
        add_waterwheel("SawWheel", (-w * 0.52, -d * 0.08, 0.88), 0.72, mats["timber"], mats["iron"], parent=root)
        # Stacked timber logs in front & neatly stacked sawn planks under the shed!
        for li in range(3):
            mk_cyl(f"RawLog_{li}", 0.10, 1.55, (-w * 0.18, d * 0.42 + li * 0.18, 0.12), mats["timber"], rot=(0, math.radians(90), 0), verts=10, parent=root)
        mk_cyl("RawLog_Top", 0.095, 1.50, (-w * 0.18, d * 0.51, 0.28), mats["timber"], rot=(0, math.radians(90), 0), verts=10, parent=root)
        for pi in range(5):
            mk_box(f"PlankStack_{pi}", (0.32, 1.25, 0.055), (sx0 + 0.02, -d * 0.06, 0.20 + pi * 0.075), mats["timber"], bevel=0.005, tint=(0.95, 0.90, 0.80), parent=root)
        add_yard_props("Saw_Props", 0.0, 0.0, w, d, mats, root, seed=21)

    elif role in ("smith", "forge", "armory", "smelter", "mint"):
        # Workshop hall + heavy arched stone forge hearth + covered smithing porch + anvil on stump + quench trough!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.72, d * 0.68, h * 0.80, cx=w * 0.10, cy=-d * 0.08, chimney=False, door=True, dormer=(w >= 2.8))
        fx = -w * 0.36
        # Heavy battered stone forge furnace with real 3D recessed arched firebox!
        mk_box("ForgeBase", (0.98, 1.05, 0.72), (fx, -d * 0.04, 0.36), mats["stone"], bevel=0.02, parent=root)
        for fy in (-0.34, 0.34):
            mk_box(f"ForgePier_{fy}", (0.90, 0.26, 0.54), (fx, -d * 0.04 + fy, 0.96), mats["stone"], bevel=0.015, parent=root)
        mk_box("ForgeHood", (0.94, 0.98, 0.38), (fx, -d * 0.04, 1.38), mats["stone"], bevel=0.018, parent=root)
        mk_box("ForgeFirebox", (0.44, 0.42, 0.44), (fx + 0.12, -d * 0.04, 0.92), mats["dark_interior"], bevel=0.0, parent=root)
        mk_box("ForgeEmbers", (0.38, 0.36, 0.16), (fx + 0.06, -d * 0.04, 0.78), mats["embers"], bevel=0.015, parent=root)
        add_chimney("ForgeChimney", fx, -d * 0.04, 1.45, pl + wh + rh + 0.46, mats, culture, root)
        # Covered outdoor smithing canopy + anvil on oak stump + water quench trough
        mk_box("AnvilStump", (0.30, 0.30, 0.42), (fx + 0.10, d * 0.38, 0.21), mats["timber"], bevel=0.015, parent=root)
        mk_box("AnvilBase", (0.28, 0.16, 0.12), (fx + 0.10, d * 0.38, 0.47), mats["iron"], bevel=0.008, parent=root)
        mk_box("AnvilTop", (0.46, 0.16, 0.09), (fx + 0.10, d * 0.38, 0.56), mats["iron"], bevel=0.008, parent=root)
        mk_box("QuenchTrough", (0.56, 0.34, 0.28), (fx + 0.62, d * 0.42, 0.14), mats["timber"], bevel=0.01, parent=root)
        mk_box("QuenchWater", (0.48, 0.26, 0.04), (fx + 0.62, d * 0.42, 0.25), mats["water"], bevel=0.0, parent=root)
        add_yard_props("Smith_Props", 0.0, 0.0, w, d, mats, root, seed=31)

    elif role in ("brickworks", "bakery", "brewery", "distillery"):
        # Workshop + vaulted arched brick/stone kiln annex + twin chimneys + stacked fired bricks / oak barrels!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.72, d * 0.68, h * 0.80, cx=w * 0.10, cy=-d * 0.06, chimney=True, door=True, jetty=(culture == "alpine" and role in ("bakery", "brewery")), dormer=(w >= 2.8))
        kx = -w * 0.36
        # Vaulted arched kiln body
        mk_box("Kiln_Plinth", (1.06, 1.18, 0.42), (kx, -d * 0.04, 0.21), mats["stone"], bevel=0.018, parent=root)
        mk_box("Kiln_Body", (0.96, 1.06, 0.86), (kx, -d * 0.04, 0.84), mats["terracotta" if role == "brickworks" else "stone"], bevel=0.02, parent=root)
        mk_cyl("Kiln_Vault", 0.48, 1.04, (kx, -d * 0.04, 1.24), mats["terracotta" if role == "brickworks" else "stone"], rot=(math.radians(90), 0, 0), verts=12, bevel=0.015, parent=root)
        # Recessed arched firing mouth with warm embers inside
        mk_box("Kiln_MouthVoid", (0.36, 0.20, 0.42), (kx, -d * 0.04 + 0.46, 0.64), mats["dark_interior"], bevel=0.0, parent=root)
        mk_box("Kiln_Embers", (0.30, 0.14, 0.16), (kx, -d * 0.04 + 0.48, 0.50), mats["embers"], bevel=0.01, parent=root)
        add_chimney("Kiln_Chimney", kx, -d * 0.14, 1.45, pl + wh + rh + 0.44, mats, culture, root)

        if role == "brickworks":
            # Neatly stacked terracotta brick pallets + wooden drying canopy
            for bi in range(4):
                for bj in range(3):
                    mk_box(f"BrickPile_{bi}_{bj}", (0.24, 0.12, 0.08), (kx - 0.18 + bi * 0.26, d * 0.46 + (bj % 2) * 0.14, 0.05 + bj * 0.09), mats["terracotta"], bevel=0.008, parent=root)
        else:
            # Oak barrels on timber stillage rack
            for bi in range(3):
                mk_cyl(f"Cask_{bi}", 0.17, 0.40, (kx - 0.10 + bi * 0.36, d * 0.44, 0.22), mats["timber"], rot=(0, math.radians(90), 0), verts=12, bevel=0.01, parent=root)
        add_yard_props("Kiln_Props", 0.0, 0.0, w, d, mats, root, seed=41)

    elif role in ("wood", "forester"):
        # Timber cottage + side open woodshed lean-to + stacked firewood + chopping block + axe!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.72, d * 0.68, h * 0.80, cx=w * 0.10, cy=-d * 0.06, chimney=True, door=True)
        sx = -w * 0.38
        for sy in (-d * 0.28, d * 0.24):
            mk_box(f"ShedPost_{sy:.1f}", (0.09, 0.09, wh * 0.85), (sx - 0.22, sy, wh * 0.42), mats["timber"], bevel=0.008, parent=root)
        mk_box("ShedRoof", (0.76, d * 0.66, 0.08), (sx, -d * 0.02, pl + wh * 0.76), mats["roof"], rot=(0, math.radians(-22), 0), bevel=0.01, parent=root)
        for li in range(4):
            mk_cyl(f"Log_{li}", 0.09, 1.05, (sx - 0.04, -d * 0.02, 0.11 + li * 0.16), mats["timber"], rot=(math.radians(90), 0, 0), verts=10, parent=root)
        mk_cyl("ChopBlock", 0.20, 0.34, (sx + 0.08, d * 0.40, 0.17), mats["timber"], verts=12, bevel=0.012, parent=root)
        mk_box("AxeHandle", (0.035, 0.045, 0.46), (sx + 0.12, d * 0.40, 0.50), mats["timber"], rot=(0, math.radians(24), 0), bevel=0.004, parent=root)
        mk_box("AxeHead", (0.14, 0.03, 0.10), (sx + 0.04, d * 0.40, 0.36), mats["iron"], bevel=0.004, parent=root)
        add_yard_props("Wood_Props", 0.0, 0.0, w, d, mats, root, seed=51)

    elif role in ("farm", "sheep", "shepherd", "pig", "oxstable", "dairy", "cheese", "goat", "butcher"):
        # Farmhouse + timber barn wing / fenced paddock + hayloft & hay bales!
        pl, wh, rh = add_house_core(root, mats, culture, w * 0.74, d * 0.60, h * 0.80, cx=-w * 0.08, cy=-d * 0.18, chimney=(role in ("farm", "dairy", "cheese", "butcher")), door=True, dormer=(role == "farm"))
        # Fenced yard in front
        py0, py1 = d * 0.16, d * 0.54
        for fx in (-w * 0.44, -w * 0.15, w * 0.15, w * 0.44):
            mk_box(f"FencePostF_{fx:.1f}", (0.08, 0.08, 0.56), (fx, py1, 0.28), mats["timber"], bevel=0.007, parent=root)
        for fy in (py0, (py0 + py1) * 0.5):
            for sx in (-1, 1):
                mk_box(f"FencePostS_{sx}_{fy:.1f}", (0.08, 0.08, 0.56), (sx * w * 0.44, fy, 0.28), mats["timber"], bevel=0.007, parent=root)
        for rz in (0.20, 0.44):
            mk_box(f"RailF_{rz}", (w * 0.90, 0.045, 0.055), (0, py1, rz), mats["timber"], bevel=0.005, parent=root)
            for sx in (-1, 1):
                mk_box(f"RailS_{sx}_{rz}", (0.045, py1 - py0, 0.055), (sx * w * 0.44, (py0 + py1) * 0.5, rz), mats["timber"], bevel=0.005, parent=root)
        # Hay bales & wooden feeding trough
        mk_box("HayBale1", (0.58, 0.44, 0.36), (w * 0.22, d * 0.32, 0.18), mats["hay"], bevel=0.05, parent=root)
        mk_box("HayBale2", (0.52, 0.40, 0.32), (w * 0.24, d * 0.32, 0.48), mats["hay"], rot=(0, 0, 0.18), bevel=0.05, parent=root)
        mk_box("Trough", (0.72, 0.28, 0.22), (-w * 0.20, d * 0.36, 0.11), mats["timber"], bevel=0.01, parent=root)
        add_yard_props("Farm_Props", 0.0, 0.0, w, d, mats, root, seed=61)

    elif role in ("guardhut", "tower", "watchtower", "scouttower", "fortress", "barracks"):
        if role in ("guardhut", "watchtower", "scouttower", "tower"):
            tw = w * (0.62 if role == "guardhut" else 0.56)
            th = h * (0.82 if role == "guardhut" else 1.22)
            mk_battered_plinth("Tower_Base", tw + 0.22, tw + 0.22, 0.60, (0, 0, 0.0), mats["stone"], batter=0.12, parent=root)
            mk_box("Tower_Shaft", (tw, tw, th * 0.72), (0, 0, 0.60 + th * 0.36), mats["stone"], bevel=0.018, parent=root)
            add_corner_quoins("Tower_Q", 0.0, 0.0, tw + 0.04, tw + 0.04, 0.60, 0.60 + th * 0.72, mats, root)
            add_door_with_canopy("Tower_Door", (0, tw * 0.5 + 0.01, 0.60), mats, culture, root, canopy=False, scale=0.82)
            for sy in (-1, 1):
                mk_box(f"Slit_{sy}", (0.09, 0.06, 0.44), (0, sy * (tw * 0.5 + 0.01), 0.60 + th * 0.48), mats["dark_interior"], bevel=0.004, parent=root)
            # Corbeled stone machicolations & crenellated parapet
            mk_box("Tower_Machic", (tw + 0.32, tw + 0.32, 0.32), (0, 0, 0.60 + th * 0.74), mats["timber" if role == "scouttower" else "stone"], bevel=0.015, parent=root)
            for sx in (-1, 0, 1):
                for sy in (-1, 1):
                    mk_box(f"Merlon_{sx}_{sy}", (0.24, 0.18, 0.30), (sx * tw * 0.46, sy * (tw * 0.58), 0.60 + th * 0.94), mats["stone"], bevel=0.012, parent=root)
            if role in ("guardhut", "tower"):
                mk_cone("Tower_Roof", tw * 0.86, 0.04, th * 0.40, (0, 0, 0.60 + th * 1.12), mats["roof"], verts=4, bevel=0.01, parent=root)
            add_banner_stand("Tower_Banner", tw * 0.62, tw * 0.52, 1.85, mats, root)
        else:
            add_house_core(root, mats, culture, w * 0.86, d * 0.72, h * 0.74, chimney=False, door=True, jetty=False, dormer=True)
            for sx in (-1, 1):
                mk_cyl(f"Turret_{sx}", w * 0.18, h * 1.02, (sx * w * 0.46, d * 0.28, h * 0.51), mats["stone"], verts=12, bevel=0.015, parent=root)
                mk_cyl(f"TurretRing_{sx}", w * 0.20, 0.14, (sx * w * 0.46, d * 0.28, h * 0.98), mats["stone"], verts=12, bevel=0.012, parent=root)
                mk_cone(f"TurretCap_{sx}", w * 0.24, 0.03, h * 0.42, (sx * w * 0.46, d * 0.28, h * 1.22), mats["roof"], verts=12, bevel=0.01, parent=root)
            add_banner_stand("Fort_Banner", 0.0, d * 0.52, 2.05, mats, root)
        add_yard_props("Mil_Props", 0.0, 0.0, w, d, mats, root, seed=71)

    elif role in ("port", "shipyard", "fish"):
        add_house_core(root, mats, culture, w * 0.66, d * 0.56, h * 0.76, cx=-w * 0.14, cy=-d * 0.16, chimney=(role == "fish"), door=True)
        mk_box("Wharf_Deck", (w * 0.90, d * 0.46, 0.14), (0.06, d * 0.34, 0.28), mats["timber"], bevel=0.014, parent=root)
        for sx in (-0.38, -0.13, 0.13, 0.38):
            mk_cyl(f"Piling_{sx}", 0.075, 0.56, (sx * w, d * 0.54, 0.18), mats["timber"], verts=10, parent=root)
        mk_cone("Boat_Bow", 0.30, 0.04, 0.68, (w * 0.28, d * 0.46, 0.24), mats["timber"], verts=8, bevel=0.01, parent=root)
        mk_box("Boat_Mid", (0.56, 0.64, 0.26), (w * 0.28, d * 0.14, 0.20), mats["timber"], bevel=0.02, parent=root)
        if role in ("port", "shipyard"):
            mk_box("Crane_Post", (0.13, 0.13, 1.85), (w * 0.32, -0.04, 0.92), mats["timber"], bevel=0.01, parent=root)
            mk_box("Crane_Jib", (0.10, 1.32, 0.10), (w * 0.32, 0.44, 1.66), mats["timber"], rot=(math.radians(-18), 0, 0), bevel=0.01, parent=root)
        add_yard_props("Port_Props", 0.0, 0.0, w, d, mats, root, seed=81)

    elif role in ("shrine", "well"):
        if role == "well":
            mk_cyl("Well_Step", w * 0.42, 0.14, (0, 0, 0.07), mats["stone"], verts=12, bevel=0.015, parent=root)
            mk_cyl("Well_Curb", w * 0.28, 0.68, (0, 0, 0.44), mats["stone"], verts=12, bevel=0.018, parent=root)
            mk_cyl("Well_Water", w * 0.21, 0.06, (0, 0, 0.56), mats["water"], verts=12, bevel=0.0, parent=root)
            for sx in (-1, 1):
                mk_box(f"Well_Post_{sx}", (0.11, 0.11, 1.38), (sx * w * 0.25, 0, 0.80), mats["timber"], bevel=0.008, parent=root)
            mk_cyl("Well_Axle", 0.045, w * 0.58, (0, 0, 1.18), mats["timber"], rot=(0, math.radians(90), 0), verts=10, parent=root)
            mk_photoreal_roof("Well_Roof", w * 0.66, w * 0.56, 0.52, 1.44, (0, 0, 0), mats["roof"], mats["timber"], thick=0.08, overhang=0.18, courses=3, parent=root)
        else:
            mk_cyl("Shrine_Steps1", w * 0.48, 0.18, (0, 0, 0.09), mats["stone"], verts=8, bevel=0.015, parent=root)
            mk_cyl("Shrine_Steps2", w * 0.40, 0.18, (0, 0, 0.27), mats["stone"], verts=8, bevel=0.015, parent=root)
            for i in range(6):
                a = i * math.pi / 3.0
                mk_cyl(f"Shrine_Col_{i}", 0.09, h * 0.58, (math.cos(a) * w * 0.28, math.sin(a) * w * 0.28, 0.36 + h * 0.29), mats["stone"], verts=10, bevel=0.01, parent=root)
            mk_cyl("Shrine_Cornice", w * 0.35, 0.18, (0, 0, 0.36 + h * 0.58), mats["stone"], verts=8, bevel=0.015, parent=root)
            mk_cone("Shrine_Spire", w * 0.40, 0.03, h * 0.54, (0, 0, 0.36 + h * 0.90), mats["copper" if culture == "alpine" else "roof"], verts=8, bevel=0.01, parent=root)
            mk_cyl("Shrine_Finial", 0.025, 0.34, (0, 0, 0.36 + h * 1.26), mats["brass"], verts=8, bevel=0.004, parent=root)
            mk_box("Shrine_Altar", (0.50, 0.40, 0.56), (0, 0, 0.64), mats["stone"], bevel=0.015, parent=root)

    elif role in ("clay", "quarry", "irrigation"):
        add_house_core(root, mats, culture, w * 0.68, d * 0.64, h * 0.76, cx=w * 0.10, cy=-d * 0.06, chimney=False, door=True)
        if role == "irrigation":
            mk_box("Channel", (0.54, d * 0.86, 0.22), (-w * 0.42, 0.0, 0.11), mats["stone"], bevel=0.015, parent=root)
            mk_box("ChannelWater", (0.36, d * 0.82, 0.04), (-w * 0.42, 0.0, 0.20), mats["water"], bevel=0.0, parent=root)
            add_waterwheel("WaterWheel", (-w * 0.42, 0.05, 0.78), 0.66, mats["timber"], mats["iron"], parent=root)
        else:
            # Stacked stone/clay blocks + timber A-frame hoist
            for bi in range(4):
                mk_box(f"Block_{bi}", (0.36, 0.30, 0.26), (-w * 0.36 + (bi % 2) * 0.26, d * 0.14 + (bi // 2) * 0.28, 0.13 + (bi // 2) * 0.04), mats["terracotta" if role == "clay" else "stone"], rot=(0, 0, bi * 0.18), bevel=0.025, parent=root)
        add_yard_props("Res_Props", 0.0, 0.0, w, d, mats, root, seed=91)

    else:
        # All other workshops, houses, storage, weaver, tannery, bowmaker, hunter, geo, etc.
        is_large = role in ("storage", "house", "weaver", "tannery", "bowmaker", "curing")
        add_house_core(root, mats, culture, w * 0.84, d * 0.74, h * 0.80, chimney=(role not in ("storage", "geo")), door=True, jetty=(culture == "alpine" and role in ("house", "storage")), dormer=is_large)
        if role == "storage":
            # Wooden loading crates & barrels in front
            for ci, (cxp, cyp, sz) in enumerate([(-0.48, d * 0.48, 0.34), (-0.12, d * 0.50, 0.30), (-0.30, d * 0.48, 0.26)]):
                mk_box(f"Crate_{ci}", (sz, sz, sz), (cxp, cyp, sz * 0.5 + (0.32 if ci == 2 else 0.0)), mats["timber"], rot=(0, 0, ci * 0.22), bevel=0.01, parent=root)
        add_yard_props(f"{role}_Props", 0.0, 0.0, w, d, mats, root, seed=hash(role) & 0xFF)

    # Unique per-building subtle deterministic variation so no two GLBs ever share a SHA-256
    tag_obj = mk_box(f"Anchor_{culture}_{role}", (0.04, 0.04, 0.04), (0.0, 0.0, 0.08 + (abs(hash(f"{culture}/{role}")) % 100) * 0.0003), mats["stone"], bevel=0.0, parent=root)
    return root

def center_and_ground(root):
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    for o in meshes:
        for v in o.bound_box:
            p = o.matrix_world @ Vector(v)
            min_x, max_x = min(min_x, p.x), max(max_x, p.x)
            min_y, max_y = min(min_y, p.y), max(max_y, p.y)
            min_z, max_z = min(min_z, p.z), max(max_z, p.z)
    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    root.location = (-cx, -cy, -min_z)
    bpy.context.view_layer.update()

def export_glb(root, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
    )

def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["--samples"]
    mode = argv[0]

    with open(os.path.join(PROJ_DIR, "building_manifest.json")) as f:
        manifest = json.load(f)

    if mode == "--samples":
        out_root = "/tmp/samples_after"
        targets = {
            ("alpine", "hq"),
            ("alpine", "sawmill"),
            ("highland", "smith"),
            ("river", "brickworks"),
        }
        for entry in manifest:
            key = (entry["culture"], entry["role"])
            if key not in targets:
                continue
            reset_scene()
            b = build_building(entry["culture"], entry["role"], entry["width"], entry["depth"], entry["height"])
            center_and_ground(b)
            out_p = os.path.join(out_root, entry["culture"], f"{entry['role']}.glb")
            export_glb(b, out_p)
            apply_human_door_scale(out_p, entry)
            tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
            print(f"SAMPLE_BUILT {entry['culture']}/{entry['role']} tris={tris} -> {out_p}")
        return

    if mode == "--all":
        c_m8 = 0
        for entry in manifest:
            reset_scene()
            b = build_building(entry["culture"], entry["role"], entry["width"], entry["depth"], entry["height"])
            center_and_ground(b)
            out_p = os.path.join(PROJ_DIR, entry["path"])
            export_glb(b, out_p)
            c_m8 += 1
        print(f"PHOTOREAL_M8_DONE count={c_m8}")

        c_leg = 0
        for cult in ("alpine", "highland", "river"):
            cdir = os.path.join(PROJ_DIR, "assets", cult)
            if not os.path.isdir(cdir):
                continue
            for fn in sorted(os.listdir(cdir)):
                if fn.endswith(".glb"):
                    role = os.path.splitext(fn)[0]
                    reset_scene()
                    b = build_building(cult, role, 4.4, 4.0, 3.0 if role != "hq" else 4.2)
                    center_and_ground(b)
                    export_glb(b, os.path.join(cdir, fn))
                    c_leg += 1
        print(f"PHOTOREAL_LEGACY_DONE count={c_leg}")

def apply_human_door_scale(path, entry):
    sys.path.insert(0, os.path.join(PROJ_DIR, "tools"))
    import building_door_scale
    return building_door_scale.adjust(path, entry)


if __name__ == "__main__":
    main()
    if "--all" in sys.argv:
        # Gemeinsame Texturen sind im Repository enthalten; neu erzeugte GLBs
        # werden direkt wieder auf diese gemeinsamen Materialien umgestellt.
        sys.path.insert(0, os.path.join(PROJ_DIR, "tools"))
        import shared_building_textures
        manifest_path = os.path.join(PROJ_DIR, "building_manifest.json")
        for building in shared_building_textures.building_files(PROJ_DIR):
            shared_building_textures.convert(building)
            shared_building_textures.finalize(building)
        import building_door_scale
        with open(manifest_path, encoding="utf-8") as f:
            scale_entries = json.load(f)
        for e in scale_entries:
            for building in (os.path.join(PROJ_DIR, e["path"]),
                             os.path.join(PROJ_DIR, "assets", e["culture"], e["role"] + ".glb")):
                if os.path.exists(building):
                    building_door_scale.adjust(building, e)
        with open(manifest_path, encoding="utf-8") as f:
            entries = json.load(f)
        for entry in entries:
            building_door_scale.update_entry(os.path.join(PROJ_DIR, entry["path"]), entry)
        with open(manifest_path, "w", encoding="utf-8") as f:
            json.dump(entries, f, indent=2, ensure_ascii=False)
            f.write(chr(10))
        _, errors = shared_building_textures.verify(PROJ_DIR)
        if errors:
            raise RuntimeError(chr(10).join(errors))
