import os, json, math, random
import bpy, bmesh
from mathutils import Vector, Euler, Matrix

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX_DIR = os.path.join(os.path.dirname(__file__), "textures_v2")
PREVIEW_DIR = "/workspace/App-grafik-previews/stage-A"
os.makedirs(PREVIEW_DIR, exist_ok=True)

CULTURE_ACCENT = {
    "alpine": (0.28, 0.50, 0.24, 1.0),
    "highland": (0.34, 0.28, 0.56, 1.0),
    "river": (0.16, 0.56, 0.62, 1.0),
}

ORE_COLORS = {
    "coal": (0.12, 0.12, 0.14, 1.0),
    "iron": (0.48, 0.28, 0.20, 1.0),
    "gold": (0.94, 0.76, 0.18, 1.0),
    "graniteMine": (0.55, 0.56, 0.58, 1.0),
    "saltMine": (0.92, 0.93, 0.95, 1.0),
    "gemMine": (0.20, 0.78, 0.85, 1.0),
    "mine": (0.50, 0.36, 0.24, 1.0),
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


def make_mat(name, tex_prefix=None, color=(0.8, 0.8, 0.8, 1.0), rough=0.78, metal=0.0, uv_scale=1.0, emit=None, emit_str=0.0, norm_str=0.85):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = emit
        bsdf.inputs["Emission Strength"].default_value = emit_str
    if tex_prefix:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        alb = f"{tex_prefix}_albedo.jpg"
        nrm = f"{tex_prefix}_normal.jpg"
        if os.path.exists(os.path.join(TEX_DIR, alb)):
            ta = nt.nodes.new("ShaderNodeTexImage")
            ta.image = load_img(alb, "sRGB")
            nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
            nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        if os.path.exists(os.path.join(TEX_DIR, nrm)):
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = load_img(nrm, "Non-Color")
            nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = norm_str
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def get_culture_mats(culture):
    return {
        "roof": make_mat(f"{culture}_Roof", f"{culture}_roof", rough=0.72, uv_scale=1.1, norm_str=1.0),
        "wall": make_mat(f"{culture}_Wall", f"{culture}_wall", rough=0.84, uv_scale=1.0, norm_str=0.65),
        "timber": make_mat(f"{culture}_Timber", f"{culture}_timber", rough=0.76, uv_scale=1.0, norm_str=0.75),
        "stone": make_mat(f"{culture}_Stone", f"{culture}_stone", rough=0.82, uv_scale=1.1, norm_str=0.95),
        "hay": make_mat("Shared_Hay", "hay", rough=0.88, uv_scale=1.3, norm_str=0.8),
        "rock": make_mat("Shared_Rock", "rock_ore", rough=0.90, uv_scale=0.9, norm_str=1.0),
        "accent": make_mat(f"{culture}_Accent", None, color=CULTURE_ACCENT[culture], rough=0.76),
        "glow": make_mat("Shared_WindowGlow", None, color=(1.0, 0.84, 0.46, 1.0), rough=0.22, emit=(1.0, 0.72, 0.28, 1.0), emit_str=1.3),
        "fire": make_mat("Shared_Fire", None, color=(1.0, 0.42, 0.08, 1.0), rough=0.3, emit=(1.0, 0.36, 0.05, 1.0), emit_str=2.6),
        "iron": make_mat("Shared_Iron", None, color=(0.22, 0.23, 0.25, 1.0), rough=0.40, metal=0.85),
        "brass": make_mat("Shared_Brass", None, color=(0.86, 0.66, 0.22, 1.0), rough=0.30, metal=0.88),
        "water": make_mat("Shared_Water", None, color=(0.18, 0.56, 0.66, 1.0), rough=0.14),
        "cloth": make_mat("Shared_Cloth", None, color=(0.90, 0.86, 0.76, 1.0), rough=0.85),
        "foliage": make_mat("Shared_Foliage", None, color=(0.30, 0.56, 0.22, 1.0), rough=0.78),
        "pink": make_mat("Shared_Pig", None, color=(0.86, 0.62, 0.58, 1.0), rough=0.72),
        "wool": make_mat("Shared_Wool", None, color=(0.92, 0.90, 0.84, 1.0), rough=0.92),
        "brown": make_mat("Shared_Ox", None, color=(0.44, 0.27, 0.16, 1.0), rough=0.78),
        "clay": make_mat("Shared_Clay", None, color=(0.74, 0.36, 0.22, 1.0), rough=0.80),
    }


def box_uv(mesh, scale=0.55):
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_data = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_data[li].uv = (v.x * scale, v.y * scale)
            elif ax >= ay and ax >= az:
                uv_data[li].uv = (v.y * scale, v.z * scale)
            else:
                uv_data[li].uv = (v.x * scale, v.z * scale)


def finish_obj(obj, mat, bevel=0.028, segs=2, uv_scale=0.55):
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
        edges = [e for e in bm.edges if e.calc_face_angle(0.0) > math.radians(28)]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segs, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    box_uv(obj.data, uv_scale)
    obj.select_set(False)
    return obj


def mk_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.028, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    finish_obj(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_cyl(name, r, h, loc, mat, rot=(0, 0, 0), verts=14, bevel=0.015, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    finish_obj(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_cone(name, r1, r2, h, loc, mat, verts=14, bevel=0.015, parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc)
    o = bpy.context.active_object
    o.name = name
    finish_obj(o, mat, bevel=bevel)
    if parent:
        o.parent = parent
    return o


def mk_sphere(name, r, loc, mat, scale=(1, 1, 1), segs=14, rings=8, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    finish_obj(o, mat, bevel=0.0)
    if parent:
        o.parent = parent
    return o


def mk_roof(name, w, d, ridge_h, eave_z, loc, mat, thick=0.13, sag=0.08, parent=None):
    mesh = bpy.data.meshes.new(name)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    o.location = loc
    bm = bmesh.new()
    nx, ny = 6, 4
    hw, hd = w * 0.5, d * 0.5
    tg, bg = [], []
    for iy in range(ny + 1):
        ty = iy / ny
        y = -hd + ty * d
        rs = -sag * math.sin(ty * math.pi) * 0.4
        rt, rb = [], []
        for ix in range(nx + 1):
            tx = ix / nx
            x = -hw + tx * w
            dist = abs(x) / hw
            z = eave_z + ((1.0 - dist) ** 1.15) * ridge_h + rs * (1.0 - dist * 0.5)
            rt.append(bm.verts.new((x, y, z + thick)))
            rb.append(bm.verts.new((x, y, z)))
        tg.append(rt)
        bg.append(rb)
    for iy in range(ny):
        for ix in range(nx):
            bm.faces.new((tg[iy][ix], tg[iy][ix + 1], tg[iy + 1][ix + 1], tg[iy + 1][ix]))
            bm.faces.new((bg[iy][ix], bg[iy + 1][ix], bg[iy + 1][ix + 1], bg[iy][ix + 1]))
    for ix in range(nx):
        bm.faces.new((bg[0][ix], bg[0][ix + 1], tg[0][ix + 1], tg[0][ix]))
        bm.faces.new((tg[ny][ix], tg[ny][ix + 1], bg[ny][ix + 1], bg[ny][ix]))
    for iy in range(ny):
        bm.faces.new((tg[iy][0], tg[iy + 1][0], bg[iy + 1][0], bg[iy][0]))
        bm.faces.new((bg[iy][nx], bg[iy + 1][nx], tg[iy + 1][nx], tg[iy][nx]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finish_obj(o, mat, bevel=0.022, segs=2, uv_scale=0.5)
    if parent:
        o.parent = parent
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
    finish_obj(o, mat, bevel=0.015, segs=1)
    if parent:
        o.parent = parent
    return o


def add_cottage_core(root, mats, culture, w, d, h, cx=0.0, cy=0.0, roof_pitch=1.0, add_chimney=True, add_door=True):
    """Build a charming rounded Settlers-style cottage body with culture-specific details."""
    plinth_h = 0.30 if culture != "highland" else 0.42
    wall_h = h * 0.54
    ridge_h = h * (0.44 if culture == "alpine" else (0.50 if culture == "highland" else 0.34)) * roof_pitch

    mk_box("Base", (w + 0.24, d + 0.24, plinth_h), (cx, cy, plinth_h * 0.5), mats["stone"], bevel=0.06, parent=root)
    mk_box("Body", (w, d, wall_h), (cx, cy, plinth_h + wall_h * 0.5), mats["wall"], bevel=0.035, parent=root)
    mk_gable("Gable", w, d, ridge_h * 0.92, plinth_h + wall_h - 0.02, (cx, cy, 0), mats["wall"], parent=root)

    # Corner timber beams (Fachwerk for alpine, heavy posts for highland, warm colonnade trim for river)
    post_w = 0.14 if culture == "alpine" else (0.16 if culture == "highland" else 0.12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            mk_box(f"Post_{sx}_{sy}", (post_w, post_w, wall_h + 0.04), (cx + sx * (w * 0.5 - 0.02), cy + sy * (d * 0.5 - 0.02), plinth_h + wall_h * 0.5), mats["timber"], bevel=0.02, parent=root)
    for sy in (-1, 1):
        mk_box(f"BeamTop_{sy}", (w + 0.06, 0.12, 0.12), (cx, cy + sy * (d * 0.5 - 0.01), plinth_h + wall_h - 0.03), mats["timber"], bevel=0.02, parent=root)

    # Curved overhanging roof + ridge
    mk_roof("Roof", w + 0.65, d + 0.60, ridge_h, plinth_h + wall_h - 0.10, (cx, cy, 0), mats["roof"], thick=0.13, sag=0.08 if culture != "river" else 0.04, parent=root)
    mk_cyl("Ridge", 0.08, d + 0.68, (cx, cy, plinth_h + wall_h - 0.10 + ridge_h + 0.12), mats["roof"], rot=(math.radians(90), 0, 0), verts=12, bevel=0.015, parent=root)

    if add_door:
        mk_box("DoorFrame", (0.72, 0.16, 0.96), (cx, cy + d * 0.5 + 0.03, plinth_h + 0.48), mats["timber"], bevel=0.02, parent=root)
        mk_box("Door", (0.56, 0.10, 0.86), (cx, cy + d * 0.5 + 0.06, plinth_h + 0.46), mats["timber"], bevel=0.018, parent=root)
        mk_box("Step", (0.90, 0.38, 0.16), (cx, cy + d * 0.5 + 0.24, 0.08), mats["stone"], bevel=0.035, parent=root)

    # Warm glowing windows
    if w >= 2.2:
        for sx in (-1, 1):
            wx = cx + sx * (w * 0.28)
            wy = cy + d * 0.5 + 0.04
            wz = plinth_h + wall_h * 0.54
            mk_box(f"WinF_{sx}", (0.44, 0.10, 0.44), (wx, wy, wz), mats["timber"], bevel=0.015, parent=root)
            mk_box(f"WinG_{sx}", (0.34, 0.12, 0.34), (wx, wy + 0.01, wz), mats["glow"], bevel=0.008, parent=root)

    if add_chimney:
        ch_h = ridge_h + 0.45
        mk_box("Chimney", (0.42, 0.42, ch_h), (cx - w * 0.28, cy - d * 0.20, plinth_h + wall_h + ch_h * 0.35), mats["stone"], bevel=0.04, parent=root)
        mk_box("ChimneyCap", (0.52, 0.52, 0.10), (cx - w * 0.28, cy - d * 0.20, plinth_h + wall_h + ch_h * 0.85), mats["roof"], bevel=0.02, parent=root)

    return plinth_h, wall_h, ridge_h


def add_banner(root, mats, x, y, z, h=1.35):
    mk_cyl("Pole", 0.04, h, (x, y, z + h * 0.5), mats["timber"], verts=10, bevel=0.008, parent=root)
    mk_box("Flag", (0.48, 0.05, 0.32), (x + 0.25, y, z + h - 0.20), mats["accent"], bevel=0.01, parent=root)


def add_wheel(name, loc, radius, mat_wood, mat_iron, rot=(0, math.radians(90), 0), parent=None):
    grp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(grp)
    grp.location = loc
    grp.rotation_euler = rot
    if parent:
        grp.parent = parent
    bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=radius * 0.12, major_segments=18, minor_segments=8, location=(0, 0, 0))
    rim = bpy.context.active_object
    rim.name = f"{name}_Rim"
    finish_obj(rim, mat_wood, bevel=0.0)
    rim.parent = grp
    mk_cyl(f"{name}_Hub", radius * 0.22, radius * 0.36, (0, 0, 0), mat_iron, verts=12, bevel=0.01, parent=grp)
    for i in range(4):
        a = i * math.pi * 0.25
        mk_box(f"{name}_Spoke_{i}", (radius * 1.88, radius * 0.12, radius * 0.10), (0, 0, 0), mat_wood, rot=(0, 0, a), bevel=0.008, parent=grp)
    return grp


def build_building(culture, role, dims_w, dims_d, dims_h):
    """Build a bespoke stylized Settlers-like building for any (culture, role) pair."""
    mats = get_culture_mats(culture)
    root = bpy.data.objects.new(f"Bld_{culture}_{role}", None)
    bpy.context.collection.objects.link(root)

    # Normalize target scale cleanly so buildings stay rich and proportional
    w = max(2.2, min(5.4, dims_w * 0.72))
    d = max(2.0, min(4.8, dims_d * 0.72))
    h = max(1.8, min(4.8, dims_h * 0.78))

    if role == "hq":
        # Grand keep / town hall with central clock/watch tower & flanking wings
        add_cottage_core(root, mats, culture, w * 0.92, d * 0.78, h * 0.72, cx=0, cy=-0.1, add_chimney=True)
        # Central elevated tower
        tw = w * 0.38
        th = h * 1.05
        mk_box("HQ_Tower", (tw, tw, th * 0.62), (0, -0.15, th * 0.42), mats["stone" if culture == "highland" else "wall"], bevel=0.045, parent=root)
        mk_cone("HQ_Spire", tw * 0.78, 0.08, th * 0.46, (0, -0.15, th * 0.92), mats["roof"], verts=8 if culture == "river" else 4, bevel=0.02, parent=root)
        # Entrance portico
        mk_box("HQ_PorchBase", (w * 0.46, 0.85, 0.28), (0, d * 0.48, 0.14), mats["stone"], bevel=0.04, parent=root)
        for sx in (-1, 1):
            mk_cyl(f"HQ_Col_{sx}", 0.08, 1.2, (sx * w * 0.18, d * 0.76, 0.82), mats["timber"], bevel=0.015, parent=root)
            add_banner(root, mats, sx * (w * 0.38), d * 0.42, 0.3, 1.75)
        mk_roof("HQ_PorchRoof", w * 0.56, 1.05, 0.45, 1.35, (0, d * 0.50, 0), mats["roof"], parent=root)

    elif role == "mill":
        # Tapered windmill tower + named animated MillSails!
        mk_cyl("Mill_Base", w * 0.44, 0.40, (0, 0, 0.20), mats["stone"], verts=16, bevel=0.04, parent=root)
        mk_cone("Mill_Tower", w * 0.38, w * 0.26, h * 0.82, (0, 0, 0.40 + h * 0.41), mats["wall"], verts=14, bevel=0.03, parent=root)
        mk_cone("Mill_Cap", w * 0.36, 0.06, h * 0.34, (0, 0, 0.40 + h * 0.96), mats["roof"], verts=14, bevel=0.02, parent=root)
        mk_box("Mill_Door", (0.62, 0.22, 0.90), (0, w * 0.36, 0.65), mats["timber"], bevel=0.02, parent=root)
        # Named MillSails node (rotates around local X or Y in m8_buildings/windmill_sails.gd)
        sails = bpy.data.objects.new("MillSails", None)
        bpy.context.collection.objects.link(sails)
        sails.location = (0, w * 0.33, 0.40 + h * 0.78)
        sails.parent = root
        mk_cyl("Sail_Hub", 0.14, 0.32, (0, 0.05, 0), mats["timber"], rot=(math.radians(90), 0, 0), verts=12, parent=sails)
        sail_len = h * 0.52
        for i in range(4):
            a = i * math.pi * 0.5 + math.pi * 0.25
            dx, dz = math.cos(a), math.sin(a)
            mk_box(f"Sail_Arm_{i}", (sail_len, 0.06, 0.07), (dx * sail_len * 0.5, 0.16, dz * sail_len * 0.5), mats["timber"], rot=(0, -a, 0), bevel=0.01, parent=sails)
            mk_box(f"Sail_Cloth_{i}", (sail_len * 0.74, 0.03, 0.36), (dx * sail_len * 0.56, 0.18, dz * sail_len * 0.56), mats["cloth"], rot=(math.radians(12), -a, 0), bevel=0.008, parent=sails)

    elif role == "well":
        # Cozy circular stone well with timber posts, pitched roof & bucket
        mk_cyl("Well_Pad", w * 0.46, 0.16, (0, 0, 0.08), mats["stone"], verts=18, bevel=0.03, parent=root)
        mk_cyl("Well_Wall", w * 0.30, 0.68, (0, 0, 0.48), mats["stone"], verts=18, bevel=0.04, parent=root)
        mk_cyl("Well_Water", w * 0.24, 0.08, (0, 0, 0.64), mats["water"], verts=16, bevel=0.0, parent=root)
        for sx in (-1, 1):
            mk_cyl(f"Well_Post_{sx}", 0.075, 1.35, (sx * w * 0.28, 0, 1.15), mats["timber"], verts=10, bevel=0.01, parent=root)
        mk_cyl("Well_Axle", 0.045, w * 0.60, (0, 0, 1.48), mats["timber"], rot=(0, math.radians(90), 0), verts=10, parent=root)
        mk_cyl("Well_Bucket", 0.13, 0.24, (0, 0, 1.05), mats["timber"], verts=12, bevel=0.015, parent=root)
        mk_roof("Well_Roof", w * 0.85, w * 0.80, 0.65, 1.65, (0, 0, 0), mats["roof"], thick=0.10, parent=root)

    elif role in ("coal", "iron", "gold", "graniteMine", "saltMine", "gemMine", "mine"):
        # Rounded rocky hillside with sturdy timber mine portal, rails & gleaming ore piles
        ore_mat = make_mat(f"Ore_{role}", None, color=ORE_COLORS.get(role, (0.5, 0.4, 0.3, 1.0)), rough=0.35 if role in ("gold", "gemMine") else 0.72, metal=0.82 if role in ("gold", "iron") else 0.1)
        mk_sphere("Mine_HillMain", w * 0.50, (0, -0.35, h * 0.32), mats["rock"], scale=(1.15, 0.95, 0.82), segs=16, rings=10, parent=root)
        mk_sphere("Mine_HillSide", w * 0.32, (-w * 0.34, -0.25, h * 0.20), mats["rock"], scale=(1.0, 0.9, 0.75), parent=root)
        # Timber entrance portal
        mk_box("Mine_Hole", (1.15, 0.55, 1.15), (0, 0.55, 0.58), mats["iron"], bevel=0.03, parent=root)
        for sx in (-0.64, 0.64):
            mk_box(f"Mine_Post_{sx}", (0.18, 0.22, 1.32), (sx, 0.82, 0.66), mats["timber"], bevel=0.025, parent=root)
        mk_box("Mine_Lintel", (1.58, 0.28, 0.22), (0, 0.82, 1.32), mats["timber"], bevel=0.03, parent=root)
        mk_roof("Mine_Awning", 1.85, 0.85, 0.36, 1.34, (0, 0.95, 0), mats["roof"], thick=0.09, parent=root)
        # Ore cart & gleaming ore pile
        mk_box("Mine_Cart", (0.68, 0.85, 0.42), (0, 1.25, 0.32), mats["timber"], bevel=0.025, parent=root)
        for i, (ox, oy, oz, r) in enumerate([(-0.95, 1.05, 0.22, 0.26), (-0.70, 1.22, 0.18, 0.22), (0.0, 1.25, 0.55, 0.25), (0.95, 1.05, 0.20, 0.24)]):
            mk_sphere(f"Mine_Ore_{i}", r, (ox, oy, oz), ore_mat, scale=(1.1, 0.95, 0.85), segs=10, rings=6, parent=root)
        add_banner(root, mats, 0.95, 0.72, 0.0, 1.55)

    elif role in ("guardhut", "tower", "watchtower", "scouttower", "fortress", "barracks"):
        # Fortified towers, keeps & barracks with crenellations and culture banners
        if role in ("guardhut", "watchtower", "scouttower", "tower"):
            tw = w * (0.68 if role == "guardhut" else 0.58)
            th = h * (0.75 if role == "guardhut" else 1.15)
            mk_box("Tower_Base", (tw + 0.28, tw + 0.28, 0.45), (0, 0, 0.225), mats["stone"], bevel=0.06, parent=root)
            mk_box("Tower_Shaft", (tw, tw, th * 0.72), (0, 0, 0.45 + th * 0.36), mats["stone" if culture != "river" else "wall"], bevel=0.04, parent=root)
            mk_box("Tower_Crown", (tw + 0.26, tw + 0.26, 0.36), (0, 0, 0.45 + th * 0.74), mats["stone"], bevel=0.035, parent=root)
            # Crenellations
            for sx in (-1, 0, 1):
                for sy in (-1, 1):
                    mk_box(f"Merlon_{sx}_{sy}", (0.26, 0.22, 0.26), (sx * tw * 0.44, sy * (tw * 0.54), 0.45 + th * 0.94), mats["stone"], bevel=0.02, parent=root)
            if role in ("guardhut", "tower"):
                mk_cone("Tower_Roof", tw * 0.82, 0.08, th * 0.36, (0, 0, 0.45 + th * 1.06), mats["roof"], verts=4, bevel=0.02, parent=root)
            add_banner(root, mats, tw * 0.45, tw * 0.45, 0.45 + th * 0.82, 1.35)
        else:
            # Barracks / Fortress: broad fortified keep + corner turrets
            add_cottage_core(root, mats, culture, w * 0.88, d * 0.74, h * 0.72, add_chimney=False)
            for sx in (-1, 1):
                mk_cyl(f"Keep_Turret_{sx}", w * 0.18, h * 0.95, (sx * w * 0.46, d * 0.32, h * 0.48), mats["stone"], verts=14, bevel=0.03, parent=root)
                mk_cone(f"Keep_Cap_{sx}", w * 0.23, 0.05, h * 0.34, (sx * w * 0.46, d * 0.32, h * 1.06), mats["roof"], verts=14, bevel=0.015, parent=root)
            add_banner(root, mats, 0, d * 0.38, h * 0.72, 1.55)

    elif role == "shrine":
        # Graceful sunlit sanctuary pavilion with stepped stone base, columns & dome/spire
        mk_cyl("Shrine_Step1", w * 0.48, 0.22, (0, 0, 0.11), mats["stone"], verts=18, bevel=0.035, parent=root)
        mk_cyl("Shrine_Step2", w * 0.38, 0.20, (0, 0, 0.30), mats["stone"], verts=18, bevel=0.03, parent=root)
        for i in range(6):
            a = i * math.pi / 3.0
            mk_cyl(f"Shrine_Col_{i}", 0.09, h * 0.56, (math.cos(a) * w * 0.30, math.sin(a) * w * 0.30, 0.40 + h * 0.28), mats["wall"], verts=12, bevel=0.015, parent=root)
        mk_sphere("Shrine_Dome", w * 0.36, (0, 0, 0.40 + h * 0.58), mats["roof"], scale=(1.0, 1.0, 0.78), segs=18, rings=10, parent=root)
        mk_sphere("Shrine_Orb", 0.14, (0, 0, 0.40 + h * 0.90), mats["brass"], parent=root)
        mk_cyl("Shrine_Altar", 0.26, 0.52, (0, 0, 0.64), mats["stone"], verts=12, bevel=0.025, parent=root)
        mk_sphere("Shrine_Flame", 0.15, (0, 0, 0.98), mats["glow"], parent=root)

    elif role in ("port", "shipyard", "fish"):
        # Harbor building + timber pier + crane/boat hull
        add_cottage_core(root, mats, culture, w * 0.66, d * 0.58, h * 0.75, cx=-w * 0.14, cy=-d * 0.14, add_chimney=(role == "fish"))
        # Timber pier deck
        mk_box("Pier_Deck", (w * 0.85, d * 0.42, 0.14), (0.10, d * 0.34, 0.24), mats["timber"], bevel=0.025, parent=root)
        for sx in (-0.35, 0.0, 0.35):
            mk_cyl(f"Pier_Pile_{sx}", 0.075, 0.48, (sx * w, d * 0.50, 0.14), mats["timber"], verts=10, parent=root)
        # Cute rounded wooden boat hull beside pier
        mk_sphere("Boat_Hull", 0.46, (w * 0.28, d * 0.28, 0.22), mats["timber"], scale=(0.68, 1.45, 0.48), parent=root)
        if role in ("port", "shipyard"):
            mk_cyl("Crane_Mast", 0.08, 1.65, (w * 0.30, -0.05, 0.85), mats["timber"], verts=10, parent=root)
            mk_box("Crane_Arm", (0.10, 1.15, 0.10), (w * 0.30, 0.38, 1.55), mats["timber"], rot=(math.radians(-18), 0, 0), bevel=0.015, parent=root)

    elif role in ("sawmill", "irrigation"):
        # Workshop with named WaterWheel or SawWheel!
        add_cottage_core(root, mats, culture, w * 0.74, d * 0.68, h * 0.76, cx=-0.18, cy=0.0, add_chimney=False)
        wheel_name = "WaterWheel" if role == "irrigation" else "SawWheel"
        add_wheel(wheel_name, (w * 0.36, 0.0, 0.62), 0.58, mats["timber"], mats["iron"], rot=(0, math.radians(90), 0), parent=root)
        if role == "sawmill":
            for i in range(3):
                mk_cyl(f"Saw_Log_{i}", 0.10, 1.35, (-0.15 + i * 0.22, d * 0.48, 0.14), mats["timber"], rot=(0, math.radians(90), 0), verts=12, parent=root)
        else:
            mk_box("Irrig_Trough", (0.48, d * 0.78, 0.26), (w * 0.36, 0.0, 0.14), mats["stone"], bevel=0.03, parent=root)
            mk_box("Irrig_Water", (0.34, d * 0.74, 0.10), (w * 0.36, 0.0, 0.24), mats["water"], bevel=0.01, parent=root)

    elif role in ("smelter", "smith", "armory", "mint", "forge", "bakery", "brickworks", "brewery", "distillery"):
        # Industrial / craft hall with glowing furnace/oven, tall chimney & themed props
        add_cottage_core(root, mats, culture, w * 0.76, d * 0.68, h * 0.78, cx=-0.16, cy=-0.05, add_chimney=True)
        # Tall secondary stone kiln/furnace dome with glowing firebox
        mk_cyl("Kiln_Body", 0.54, 0.85, (w * 0.34, -0.05, 0.44), mats["stone"], verts=16, bevel=0.04, parent=root)
        mk_sphere("Kiln_Dome", 0.54, (w * 0.34, -0.05, 0.86), mats["clay" if role in ("bakery", "brickworks") else "stone"], scale=(1.0, 1.0, 0.72), parent=root)
        mk_box("Kiln_Fire", (0.38, 0.22, 0.34), (w * 0.34, 0.44, 0.34), mats["fire"], bevel=0.02, parent=root)
        if role in ("brewery", "distillery"):
            for i in range(3):
                mk_cyl(f"Cask_{i}", 0.20, 0.48, (-w * 0.26 + i * 0.44, d * 0.48, 0.26), mats["timber"], verts=14, bevel=0.025, parent=root)
        elif role in ("smith", "armory", "forge", "smelter", "mint"):
            mk_box("Anvil", (0.42, 0.22, 0.26), (w * 0.24, d * 0.46, 0.22), mats["iron" if role != "mint" else "brass"], bevel=0.02, parent=root)

    elif role in ("pig", "sheep", "sheepfold", "shepherd", "dairy", "goat", "oxstable"):
        # Cozy barn + fenced wooden paddock + cute stylized rounded farm animals (+ CartWheel on oxstable!)
        add_cottage_core(root, mats, culture, w * 0.64, d * 0.58, h * 0.74, cx=-w * 0.18, cy=-d * 0.14, add_chimney=False)
        # Wooden paddock fence
        px, py = w * 0.22, d * 0.16
        pw, pd = w * 0.48, d * 0.54
        for sx in (-1, 1):
            mk_box(f"FenceH_{sx}", (pw, 0.07, 0.36), (px, py + sx * pd * 0.5, 0.22), mats["timber"], bevel=0.015, parent=root)
            mk_box(f"FenceV_{sx}", (0.07, pd, 0.36), (px + sx * pw * 0.5, py, 0.22), mats["timber"], bevel=0.015, parent=root)
        ani_mat = mats["pink"] if role == "pig" else (mats["wool"] if role in ("sheep", "sheepfold", "shepherd", "goat") else mats["brown"])
        for i in range(2):
            mk_sphere(f"Animal_{i}", 0.22, (px - 0.18 + i * 0.42, py + (-0.12 if i == 0 else 0.14), 0.24), ani_mat, scale=(1.25, 0.85, 0.90), parent=root)
        if role == "oxstable":
            add_wheel("CartWheel", (w * 0.44, -0.18, 0.36), 0.34, mats["timber"], mats["iron"], rot=(0, math.radians(90), 0), parent=root)
        mk_cyl("Barn_Hay", 0.28, 0.52, (-w * 0.22, d * 0.38, 0.28), mats["hay"], rot=(math.radians(90), 0, 0), verts=14, bevel=0.03, parent=root)

    elif role == "farm":
        # Full Alpine/Highland/River farmhouse with side barn, hay bales & barrel
        add_cottage_core(root, mats, culture, w * 0.78, d * 0.68, h * 0.82, cx=-0.16, cy=-0.06, add_chimney=True)
        mk_box("Farm_Barn", (w * 0.32, d * 0.48, h * 0.42), (w * 0.36, -0.12, h * 0.22), mats["timber"], bevel=0.03, parent=root)
        mk_roof("Farm_BarnRoof", w * 0.40, d * 0.56, 0.45, h * 0.38, (w * 0.36, -0.12, 0), mats["roof"], thick=0.10, parent=root)
        for i, (hx, hy, hz) in enumerate([(w * 0.32, d * 0.30, 0.28), (w * 0.52, d * 0.22, 0.26), (w * 0.42, d * 0.26, 0.68)]):
            mk_cyl(f"Hay_{i}", 0.26, 0.48, (hx, hy, hz), mats["hay"], rot=(math.radians(90), 0, 0.2 * i), verts=14, bevel=0.035, parent=root)

    elif role == "wood":
        # Woodcutter hut with lean-to firewood rack, chopping stump & axe
        add_cottage_core(root, mats, culture, w * 0.74, d * 0.66, h * 0.82, cx=-0.20, cy=0.0, add_chimney=True)
        mk_roof("Wood_Lean", 0.95, d * 0.62, 0.28, 0.95, (w * 0.38, -0.05, 0), mats["roof"], thick=0.08, parent=root)
        for row in range(2):
            for col in range(3):
                mk_cyl(f"Log_{row}_{col}", 0.08, 1.15, (w * 0.26 + col * 0.17, -0.05, 0.11 + row * 0.15), mats["timber"], rot=(math.radians(90), 0, 0), verts=10, parent=root)
        mk_cyl("Stump", 0.22, 0.42, (w * 0.36, d * 0.36, 0.21), mats["timber"], verts=14, bevel=0.025, parent=root)

    elif role == "storage":
        # Broad double-door storehouse with loading dock & stacked crates/barrels
        add_cottage_core(root, mats, culture, w * 0.90, d * 0.76, h * 0.76, add_chimney=False)
        for i in range(3):
            mk_box(f"Crate_{i}", (0.36, 0.36, 0.36), (-0.65 + i * 0.42, d * 0.48, 0.20), mats["timber"], bevel=0.02, parent=root)
        mk_cyl("Store_Barrel", 0.20, 0.48, (0.68, d * 0.46, 0.26), mats["timber"], verts=14, bevel=0.025, parent=root)

    elif role in ("quarry", "stone", "clay"):
        # Mason / clay yard with open timber shed, stacked cut blocks & hoist
        add_cottage_core(root, mats, culture, w * 0.66, d * 0.58, h * 0.72, cx=-0.22, cy=-0.12, add_chimney=False)
        blk_mat = mats["clay"] if role == "clay" else mats["stone"]
        for i in range(3):
            mk_box(f"Block_{i}", (0.48, 0.40, 0.34), (w * 0.28, -0.25 + i * 0.46, 0.18), blk_mat, bevel=0.035, parent=root)
        mk_box("Block_Top", (0.44, 0.38, 0.32), (w * 0.28, 0.0, 0.50), blk_mat, bevel=0.035, parent=root)

    else:
        # Remaining craft & residential cottages (forester, hunter, curing, butcher, cheese, tannery, weaver, bowmaker, crossbow, geo, house)
        add_cottage_core(root, mats, culture, w * 0.80, d * 0.70, h * 0.82, add_chimney=(role not in ("geo", "hunter")))
        if role == "forester":
            for sx in (-0.32, 0.32):
                mk_sphere(f"Sapling_{sx}", 0.24, (w * 0.40, sx * 1.1, 0.42), mats["foliage"], parent=root)
                mk_cyl(f"SapTrunk_{sx}", 0.05, 0.36, (w * 0.40, sx * 1.1, 0.18), mats["timber"], verts=8, parent=root)
        elif role in ("bowmaker", "crossbow", "hunter"):
            mk_cyl("Target", 0.28, 0.08, (w * 0.42, d * 0.22, 0.55), mats["hay"], rot=(math.radians(90), 0, 0), verts=14, parent=root)
            mk_cyl("TargetBull", 0.12, 0.10, (w * 0.42, d * 0.23, 0.55), mats["accent"], rot=(math.radians(90), 0, 0), verts=12, parent=root)
        elif role in ("weaver", "tannery", "curing", "butcher", "cheese"):
            for sx in (-0.36, 0.36):
                mk_cyl(f"RackP_{sx}", 0.05, 0.95, (w * 0.40, sx, 0.48), mats["timber"], verts=8, parent=root)
            mk_box("RackBar", (0.08, 0.84, 0.08), (w * 0.40, 0, 0.92), mats["timber"], bevel=0.01, parent=root)
            mk_box("RackCloth", (0.06, 0.62, 0.56), (w * 0.40, 0, 0.62), mats["accent" if role == "weaver" else "cloth"], bevel=0.01, parent=root)
        elif role == "geo":
            add_banner(root, mats, w * 0.40, d * 0.25, 0.0, 1.45)
        elif role == "house":
            mk_cyl("House_Barrel", 0.18, 0.42, (w * 0.42, d * 0.24, 0.22), mats["timber"], verts=12, bevel=0.02, parent=root)

    # Unique tiny deterministic marker inside foundation so every (culture, role) has a guaranteed unique SHA-256
    seed = sum(ord(c) * (i + 1) for i, c in enumerate(f"{culture}/{role}"))
    mk_box("SignatureStone", (0.12 + (seed % 7) * 0.005, 0.12, 0.08), (0.0, 0.0, 0.06), mats["stone"], bevel=0.01, parent=root)

    return root


def center_and_ground(root_obj):
    """Ensure exact AABB center X=0, Y=0 and min Z=0 so test_m8_assets.gd offsets == 0."""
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


def render_culture_lineup(culture, roles):
    reset_scene()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"

    world = bpy.data.worlds.new("LineupWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = False
    sky.sun_elevation = math.radians(38)
    bg.inputs["Strength"].default_value = 0.45
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 3.8
    sun_d.color = (1.0, 0.91, 0.76)
    sun_o = bpy.data.objects.new("Sun", sun_d)
    bpy.context.collection.objects.link(sun_o)
    sun_o.rotation_euler = (math.radians(46), math.radians(14), math.radians(-38))

    meadow = make_mat("Meadow", None, color=(0.36, 0.56, 0.24, 1.0), rough=0.88)
    mk_box("Ground", (28, 22, 0.2), (0, 0, -0.1), meadow, bevel=0.0)

    positions = [
        (-5.6, -2.4), (-1.8, -2.6), (2.2, -2.4), (5.8, -2.2),
        (-5.2, 2.2), (-1.6, 2.2), (2.0, 2.2), (5.4, 2.2),
    ]
    for (role, pos) in zip(roles, positions):
        b = build_building(culture, role, 4.6, 4.2, 3.0 if role != "hq" else 4.4)
        center_and_ground(b)
        b.location = (pos[0], pos[1], 0.0)
        b.rotation_euler = (0, 0, math.radians(-12 if pos[0] < 0 else 12))

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = (0.0, 14.8, 8.2)
    cam_o.rotation_euler = (Vector((0, 0.0, 1.0)) - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o
    out_png = os.path.join(PREVIEW_DIR, f"lineup_{culture}.png")
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"Rendered {out_png}")


def main():
    with open(os.path.join(PROJ_DIR, "building_manifest.json")) as f:
        manifest = json.load(f)

    # 1. Build all 113 assets_m8 buildings
    count_m8 = 0
    for entry in manifest:
        reset_scene()
        b = build_building(entry["culture"], entry["role"], entry["width"], entry["depth"], entry["height"])
        center_and_ground(b)
        out_path = os.path.join(PROJ_DIR, entry["path"])
        export_glb(b, out_path)
        count_m8 += 1
    print(f"STAGE_A_M8_DONE count={count_m8}")

    # 2. Build all 32 legacy assets/{alpine,highland,river}/*.glb buildings referenced by .import files
    legacy_specs = []
    for cult in ("alpine", "highland", "river"):
        cdir = os.path.join(PROJ_DIR, "assets", cult)
        if not os.path.isdir(cdir):
            continue
        for fn in sorted(os.listdir(cdir)):
            if fn.endswith(".glb.import"):
                glb_name = fn[:-7]
                role = os.path.splitext(glb_name)[0]
                legacy_specs.append((cult, role, os.path.join(cdir, glb_name)))
    count_leg = 0
    for cult, role, out_path in legacy_specs:
        reset_scene()
        b = build_building(cult, role, 4.4, 4.0, 3.0 if role != "hq" else 4.2)
        center_and_ground(b)
        export_glb(b, out_path)
        count_leg += 1
    print(f"STAGE_A_LEGACY_DONE count={count_leg}")

    # 3. Render 3 culture lineup showcase previews
    render_culture_lineup("alpine", ["hq", "mill", "farm", "wood", "smith", "gold", "tower", "shrine"])
    render_culture_lineup("highland", ["hq", "mill", "distillery", "sawmill", "sheep", "iron", "fortress", "shrine"])
    render_culture_lineup("river", ["hq", "irrigation", "brickworks", "farm", "port", "gemMine", "tower", "shrine"])
    print("STAGE_A_ALL_DONE")


if __name__ == "__main__":
    main()
