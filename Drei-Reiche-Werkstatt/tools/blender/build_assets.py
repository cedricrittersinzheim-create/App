import os
import math
import random
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX_DIR = os.path.join(os.path.dirname(__file__), "textures")
PREVIEW_DIR = "/workspace/App-grafik-previews"
os.makedirs(PREVIEW_DIR, exist_ok=True)
os.makedirs(os.path.join(PROJ_DIR, "assets_m8", "alpine"), exist_ok=True)
os.makedirs(os.path.join(PROJ_DIR, "assets_m8", "nature"), exist_ok=True)
os.makedirs(os.path.join(PROJ_DIR, "assets_m8", "characters"), exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 768
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    scene.view_settings.exposure = 0.15


def setup_world_and_lights(sun_rot=(math.radians(48), math.radians(15), math.radians(-38))):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("SettlersWorld")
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
    sky.sun_rotation = math.radians(35)
    sky.air_density = 1.15
    sky.dust_density = 1.35
    bg.inputs["Strength"].default_value = 0.42
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Warm golden-afternoon key sun
    sun_data = bpy.data.lights.new("WarmSun", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.91, 0.76)
    sun_data.angle = math.radians(3.5)
    sun_obj = bpy.data.objects.new("WarmSun", sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = sun_rot

    # Soft cool sky fill light from opposite side
    fill_data = bpy.data.lights.new("SkyFill", type="AREA")
    fill_data.energy = 110.0
    fill_data.color = (0.76, 0.88, 1.0)
    fill_data.size = 7.0
    fill_obj = bpy.data.objects.new("SkyFill", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-5.5, 5.0, 4.5)
    direction = Vector((0, 0, 1.0)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def load_image(path: str, colorspace: str = "sRGB"):
    name = os.path.basename(path)
    if name in bpy.data.images:
        img = bpy.data.images[name]
    else:
        img = bpy.data.images.load(path)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def make_pbr_mat(
    name: str,
    tex_prefix: str = None,
    base_color=(0.8, 0.8, 0.8, 1.0),
    roughness=0.75,
    metallic=0.0,
    normal_strength=0.9,
    uv_scale=1.0,
    emission_color=None,
    emission_strength=0.0,
    subsurface=0.0,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if subsurface > 0.0 and "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface
        if "Subsurface Scale" in bsdf.inputs:
            bsdf.inputs["Subsurface Scale"].default_value = 0.08
    if emission_color is not None:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    if tex_prefix:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        nt.links.new(tc.outputs["UV"], mapping.inputs["Vector"])

        alb_path = os.path.join(TEX_DIR, f"{tex_prefix}_albedo.png")
        norm_path = os.path.join(TEX_DIR, f"{tex_prefix}_normal.png")
        rough_path = os.path.join(TEX_DIR, f"{tex_prefix}_rough.png")

        if os.path.exists(alb_path):
            tex_a = nt.nodes.new("ShaderNodeTexImage")
            tex_a.image = load_image(alb_path, "sRGB")
            nt.links.new(mapping.outputs["Vector"], tex_a.inputs["Vector"])
            if base_color != (1.0, 1.0, 1.0, 1.0) and base_color != (0.8, 0.8, 0.8, 1.0):
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.blend_type = "MULTIPLY"
                mix.inputs["Factor"].default_value = 1.0
                mix.inputs[7].default_value = base_color
                nt.links.new(tex_a.outputs["Color"], mix.inputs[6])
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            else:
                nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

        if os.path.exists(rough_path):
            tex_r = nt.nodes.new("ShaderNodeTexImage")
            tex_r.image = load_image(rough_path, "Non-Color")
            nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

        if os.path.exists(norm_path):
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = load_image(norm_path, "Non-Color")
            nt.links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = normal_strength
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def get_materials():
    return {
        "roof": make_pbr_mat("Mat_Roof", "roof_terracotta", (1.0, 1.0, 1.0, 1.0), normal_strength=1.1, uv_scale=1.2),
        "roof_dark": make_pbr_mat("Mat_RoofDark", "roof_terracotta", (0.82, 0.72, 0.66, 1.0), normal_strength=1.0, uv_scale=1.2),
        "plaster": make_pbr_mat("Mat_Plaster", "plaster_warm", (1.0, 1.0, 1.0, 1.0), normal_strength=0.65, uv_scale=1.0),
        "timber": make_pbr_mat("Mat_Timber", "timber_oak", (1.0, 1.0, 1.0, 1.0), normal_strength=0.85, uv_scale=1.0),
        "timber_light": make_pbr_mat("Mat_TimberLight", "timber_oak", (1.35, 1.25, 1.10, 1.0), normal_strength=0.75, uv_scale=1.0),
        "cobble": make_pbr_mat("Mat_Cobble", "cobble_stone", (1.0, 1.0, 1.0, 1.0), normal_strength=1.2, uv_scale=1.2),
        "bark": make_pbr_mat("Mat_Bark", "bark_oak", (1.0, 1.0, 1.0, 1.0), normal_strength=1.2, uv_scale=1.5),
        "foliage": make_pbr_mat("Mat_Foliage", "foliage_leaf", (1.0, 1.0, 1.0, 1.0), normal_strength=0.75, uv_scale=1.4, subsurface=0.25),
        "foliage_sun": make_pbr_mat("Mat_FoliageSun", "foliage_leaf", (1.16, 1.12, 0.85, 1.0), normal_strength=0.7, uv_scale=1.4, subsurface=0.3),
        "tunic": make_pbr_mat("Mat_Tunic", "cloth_tunic", (1.0, 1.0, 1.0, 1.0), normal_strength=0.65, uv_scale=2.0),
        "hay": make_pbr_mat("Mat_Hay", "hay_straw", (1.0, 1.0, 1.0, 1.0), normal_strength=0.95, uv_scale=1.4),
        "window_glow": make_pbr_mat("Mat_WindowGlow", None, (1.0, 0.82, 0.44, 1.0), roughness=0.22, emission_color=(1.0, 0.72, 0.30, 1.0), emission_strength=1.4),
        "iron": make_pbr_mat("Mat_Iron", None, (0.20, 0.21, 0.23, 1.0), roughness=0.42, metallic=0.85),
        "brass": make_pbr_mat("Mat_Brass", None, (0.85, 0.65, 0.24, 1.0), roughness=0.28, metallic=0.90),
        "ivory": make_pbr_mat("Mat_Ivory", "plaster_warm", (1.06, 1.04, 0.96, 1.0), normal_strength=0.25, uv_scale=1.0),
        "skin": make_pbr_mat("Mat_Skin", None, (0.88, 0.68, 0.52, 1.0), roughness=0.58, subsurface=0.22),
        "leather": make_pbr_mat("Mat_Leather", None, (0.30, 0.17, 0.09, 1.0), roughness=0.52),
        "trousers": make_pbr_mat("Mat_Trousers", None, (0.58, 0.50, 0.38, 1.0), roughness=0.85),
        "shutter": make_pbr_mat("Mat_Shutter", "timber_oak", (0.52, 0.86, 0.56, 1.0), normal_strength=0.5, uv_scale=1.0),
        "flower_red": make_pbr_mat("Mat_FlowerRed", None, (0.86, 0.24, 0.20, 1.0), roughness=0.6),
        "flower_gold": make_pbr_mat("Mat_FlowerGold", None, (0.95, 0.76, 0.18, 1.0), roughness=0.6),
        "hair": make_pbr_mat("Mat_Hair", None, (0.24, 0.14, 0.07, 1.0), roughness=0.65),
        "eye": make_pbr_mat("Mat_Eye", None, (0.06, 0.05, 0.05, 1.0), roughness=0.12),
        "meadow": make_pbr_mat("Mat_Meadow", "foliage_leaf", (0.88, 0.94, 0.76, 1.0), normal_strength=0.35, uv_scale=5.0),
    }


def box_uv_project(obj, scale=0.6):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            if az >= ax and az >= ay:
                uv = (v.x * scale, v.y * scale)
            elif ax >= ay and ax >= az:
                uv = (v.y * scale, v.z * scale)
            else:
                uv = (v.x * scale, v.z * scale)
            uv_layer[loop_idx].uv = uv


def finalize_mesh(obj, mat, bevel_width=0.03, bevel_segs=3, smooth=True, uv_scale=0.6, subsurf=0):
    if mat is not None:
        if len(obj.data.materials) == 0:
            obj.data.materials.append(mat)
        else:
            obj.data.materials[0] = mat
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel_width > 0:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = bevel_width
        bev.segments = bevel_segs
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(28)
        bev.use_clamp_overlap = True
        bpy.ops.object.modifier_apply(modifier=bev.name)
    if subsurf > 0:
        ss = obj.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = subsurf
        ss.render_levels = subsurf
        bpy.ops.object.modifier_apply(modifier=ss.name)
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
    box_uv_project(obj, scale=uv_scale)
    obj.select_set(False)
    return obj


def add_box(name, size, loc, mat, rot=(0, 0, 0), bevel=0.03, segs=3, uv_scale=0.6, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    finalize_mesh(obj, mat, bevel_width=bevel, bevel_segs=segs, smooth=True, uv_scale=uv_scale)
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, radius, depth, loc, mat, rot=(0, 0, 0), verts=18, bevel=0.018, uv_scale=0.8, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    finalize_mesh(obj, mat, bevel_width=bevel, bevel_segs=2, smooth=True, uv_scale=uv_scale)
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, radius, loc, mat, scale=(1, 1, 1), segs=20, rings=12, uv_scale=0.8, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    finalize_mesh(obj, mat, bevel_width=0.0, smooth=True, uv_scale=uv_scale)
    if parent:
        obj.parent = parent
    return obj


def add_pitched_roof(name, width, depth, ridge_h, eave_z, loc, mat, thickness=0.14, sag=0.10, parent=None):
    """Smooth, gently sagged Settlers-style pitched roof with thick beveled eaves."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc

    bm = bmesh.new()
    nx, ny = 8, 8
    hw = width * 0.5
    hd = depth * 0.5
    top_grid = []
    bot_grid = []
    for iy in range(ny + 1):
        ty = iy / ny
        y = -hd + ty * depth
        # Gentle organic ridge curve (slight Settlers charm sag in the middle)
        ridge_sag = -sag * math.sin(ty * math.pi) * 0.45
        row_t = []
        row_b = []
        for ix in range(nx + 1):
            tx = ix / nx
            x = -hw + tx * width
            dist = abs(x) / hw  # 0 at ridge, 1 at eave
            # Slight concave flare near eaves for warm medieval silhouette
            z_curve = (1.0 - dist) ** 1.18 * ridge_h + ridge_sag * (1.0 - dist * 0.5)
            z = eave_z + z_curve
            row_t.append(bm.verts.new((x, y, z + thickness)))
            row_b.append(bm.verts.new((x, y, z)))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for iy in range(ny):
        for ix in range(nx):
            bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
            bm.faces.new((bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1], bot_grid[iy][ix + 1]))

    # Side rims
    for ix in range(nx):
        bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
        bm.faces.new((top_grid[ny][ix], top_grid[ny][ix + 1], bot_grid[ny][ix + 1], bot_grid[ny][ix]))
    for iy in range(ny):
        bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
        bm.faces.new((bot_grid[iy][nx], bot_grid[iy + 1][nx], top_grid[iy + 1][nx], top_grid[iy][nx]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    finalize_mesh(obj, mat, bevel_width=0.028, bevel_segs=3, smooth=True, uv_scale=0.55)
    if parent:
        obj.parent = parent
    return obj


def add_gable_prism(name, width, depth, ridge_h, base_z, loc, mat, parent=None):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    bm = bmesh.new()
    hw, hd = width * 0.5, depth * 0.5
    v0 = bm.verts.new((-hw, -hd, base_z))
    v1 = bm.verts.new((hw, -hd, base_z))
    v2 = bm.verts.new((0, -hd, base_z + ridge_h))
    v3 = bm.verts.new((-hw, hd, base_z))
    v4 = bm.verts.new((hw, hd, base_z))
    v5 = bm.verts.new((0, hd, base_z + ridge_h))
    bm.faces.new((v0, v1, v2))
    bm.faces.new((v4, v3, v5))
    bm.faces.new((v0, v2, v5, v3))
    bm.faces.new((v1, v4, v5, v2))
    bm.faces.new((v0, v3, v4, v1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    finalize_mesh(obj, mat, bevel_width=0.02, bevel_segs=2, smooth=True, uv_scale=0.6)
    if parent:
        obj.parent = parent
    return obj


def add_window(prefix, loc, rot_z, mats, parent):
    r = bpy.data.objects.new(f"{prefix}_Grp", None)
    bpy.context.collection.objects.link(r)
    r.location = loc
    r.rotation_euler = (0, 0, rot_z)
    r.parent = parent
    add_box(f"{prefix}_Frame", (0.56, 0.12, 0.58), (0, 0, 0), mats["timber"], bevel=0.02, parent=r)
    add_box(f"{prefix}_Pane", (0.44, 0.14, 0.46), (0, 0.01, 0), mats["window_glow"], bevel=0.01, parent=r)
    add_box(f"{prefix}_MullV", (0.045, 0.16, 0.48), (0, 0.015, 0), mats["timber"], bevel=0.008, parent=r)
    add_box(f"{prefix}_MullH", (0.48, 0.16, 0.045), (0, 0.015, 0), mats["timber"], bevel=0.008, parent=r)
    add_box(f"{prefix}_Sill", (0.66, 0.18, 0.08), (0, 0.03, -0.31), mats["timber_light"], bevel=0.018, parent=r)
    # Charming open shutters
    for s in (-1, 1):
        add_box(f"{prefix}_Shut_{s}", (0.24, 0.05, 0.52), (s * 0.40, 0.05, 0), mats["shutter"], rot=(0, 0, s * -0.18), bevel=0.015, parent=r)
    # Tiny flower box with colorful blossoms
    add_box(f"{prefix}_FBox", (0.54, 0.15, 0.12), (0, 0.09, -0.36), mats["timber"], bevel=0.015, parent=r)
    for idx, fx in enumerate((-0.17, -0.06, 0.06, 0.17)):
        add_sphere(f"{prefix}_Fl_{idx}", 0.06, (fx, 0.11, -0.28), mats["flower_red" if idx % 2 == 0 else "flower_gold"], parent=r)


def build_woodcutter_hut(mats):
    """Alpine Woodcutter Hut (~4.5 x 4.2 x 2.3 m matching building_manifest.json)."""
    root = bpy.data.objects.new("WoodcutterHut", None)
    bpy.context.collection.objects.link(root)

    # Rounded cobblestone foundation plinth
    add_box("Hut_CobbleBase", (3.1, 2.75, 0.34), (-0.25, 0.0, 0.17), mats["cobble"], bevel=0.07, segs=4, parent=root)
    # Warm cream plaster cabin body
    add_box("Hut_BodyPlaster", (2.82, 2.48, 1.18), (-0.25, 0.0, 0.90), mats["plaster"], bevel=0.04, segs=3, parent=root)
    add_gable_prism("Hut_GablePlaster", 2.82, 2.48, 0.88, 1.48, (-0.25, 0.0, 0.0), mats["plaster"], parent=root)

    # Rounded corner oak posts & horizontal Fachwerk beams
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Hut_Post_{sx}_{sy}", (0.19, 0.19, 1.24), (-0.25 + sx * 1.38, sy * 1.21, 0.92), mats["timber"], bevel=0.03, parent=root)
    for sy in (-1, 1):
        add_box(f"Hut_BeamTop_{sy}", (2.94, 0.16, 0.15), (-0.25, sy * 1.22, 1.47), mats["timber"], bevel=0.025, parent=root)
        add_box(f"Hut_BeamBot_{sy}", (2.94, 0.16, 0.14), (-0.25, sy * 1.22, 0.36), mats["timber"], bevel=0.025, parent=root)
    for sx in (-1, 1):
        add_box(f"Hut_SideBeam_{sx}", (0.16, 2.58, 0.15), (-0.25 + sx * 1.39, 0.0, 1.47), mats["timber"], bevel=0.025, parent=root)

    # Cozy sagged terracotta roof + ridge cap
    add_pitched_roof("Hut_Shingles", 3.55, 3.15, 0.98, 1.35, (-0.25, 0.0, 0.0), mats["roof"], thickness=0.14, sag=0.12, parent=root)
    add_cyl("Hut_Ridge", 0.09, 3.24, (-0.25, 0.0, 2.43), mats["roof_dark"], rot=(math.radians(90), 0, 0), bevel=0.02, parent=root)

    # Rounded stone chimney with terracotta cap
    add_box("Hut_Chimney", (0.48, 0.48, 1.15), (-0.95, -0.58, 1.98), mats["cobble"], bevel=0.06, segs=3, parent=root)
    add_box("Hut_ChimneyRim", (0.58, 0.58, 0.12), (-0.95, -0.58, 2.56), mats["roof_dark"], bevel=0.03, parent=root)

    # Front oak doorway + awning + steps
    add_box("Hut_DoorFrame", (0.86, 0.18, 1.12), (-0.25, 1.26, 0.88), mats["timber"], bevel=0.025, parent=root)
    add_box("Hut_DoorLeaf", (0.68, 0.10, 1.00), (-0.25, 1.28, 0.85), mats["timber_light"], bevel=0.02, parent=root)
    add_sphere("Hut_DoorKnob", 0.04, (-0.02, 1.36, 0.84), mats["iron"], parent=root)
    add_box("Hut_Step", (1.05, 0.48, 0.18), (-0.25, 1.50, 0.09), mats["cobble"], bevel=0.04, parent=root)

    # Warm lit windows
    add_window("Hut_WinL", (-1.65, 0.05, 0.98), -math.pi * 0.5, mats, root)
    add_window("Hut_WinF", (0.62, 1.24, 0.98), 0.0, mats, root)

    # Side lean-to log shed with stacked split firewood
    add_pitched_roof("Hut_LeanRoof", 1.25, 2.35, 0.34, 1.02, (1.58, -0.10, 0.0), mats["roof_dark"], thickness=0.10, sag=0.04, parent=root)
    for sy in (-1.05, 0.85):
        add_cyl(f"Hut_LeanPost_{sy}", 0.075, 1.08, (2.05, sy, 0.54), mats["timber"], bevel=0.015, parent=root)
    # Stacked logs under lean-to
    for row in range(3):
        for col in range(4 - (row % 2)):
            lx = 1.42 + col * 0.21 + (row % 2) * 0.10
            lz = 0.12 + row * 0.18
            add_cyl(f"Hut_Log_{row}_{col}", 0.095, 1.45, (lx, -0.10, lz), mats["bark"] if (row + col) % 2 == 0 else mats["timber_light"], rot=(math.radians(90), 0, 0), verts=14, bevel=0.015, parent=root)

    # Chopping block stump + stuck axe in front-right yard
    add_cyl("Hut_Stump", 0.26, 0.46, (1.42, 1.28, 0.23), mats["bark"], verts=16, bevel=0.035, parent=root)
    add_cyl("Hut_StumpTop", 0.23, 0.04, (1.42, 1.28, 0.46), mats["timber_light"], verts=16, bevel=0.01, parent=root)
    add_cyl("Hut_AxeHandle", 0.028, 0.62, (1.55, 1.28, 0.68), mats["timber_light"], rot=(0, math.radians(-38), 0), verts=12, bevel=0.008, parent=root)
    add_box("Hut_AxeBlade", (0.20, 0.045, 0.14), (1.38, 1.28, 0.52), mats["iron"], rot=(0, math.radians(22), 0), bevel=0.012, parent=root)

    return root


def build_farmhouse(mats):
    """Warm Alpine Half-Timbered Farmhouse (~4.8 x 4.6 x 3.2 m matching building_manifest.json)."""
    root = bpy.data.objects.new("AlpineFarmhouse", None)
    bpy.context.collection.objects.link(root)

    # Rounded stone foundation
    add_box("Farm_CobbleBase", (3.6, 3.1, 0.42), (-0.30, -0.15, 0.21), mats["cobble"], bevel=0.08, segs=4, parent=root)
    # Main two-story plaster house
    add_box("Farm_MainWall", (3.32, 2.80, 1.56), (-0.30, -0.15, 1.18), mats["plaster"], bevel=0.045, segs=3, parent=root)
    add_gable_prism("Farm_MainGable", 3.32, 2.80, 1.22, 1.95, (-0.30, -0.15, 0.0), mats["plaster"], parent=root)

    # Half-timbering (Fachwerk) beams
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            add_box(f"Farm_Post_{sx}_{sy}", (0.18, 0.18, 1.62), (-0.30 + sx * 1.62, -0.15 + sy * 1.37, 1.20), mats["timber"], bevel=0.028, parent=root)
    for z in (0.44, 1.20, 1.94):
        for sy in (-1, 1):
            add_box(f"Farm_HBeam_{z:.1f}_{sy}", (3.40, 0.15, 0.15), (-0.30, -0.15 + sy * 1.372, z), mats["timber"], bevel=0.024, parent=root)
        for sx in (-1, 1):
            add_box(f"Farm_SBeam_{z:.1f}_{sx}", (0.16, 2.92, 0.15), (-0.30 + sx * 1.63, -0.15, z), mats["timber"], bevel=0.024, parent=root)
    # Diagonal Fachwerk braces on front facade
    for sx in (-1, 1):
        add_box(f"Farm_Brace_{sx}", (0.12, 0.14, 0.92), (-0.30 + sx * 1.18, 1.24, 1.58), mats["timber"], rot=(0, sx * math.radians(36), 0), bevel=0.02, parent=root)

    # Steep, curved Settlers terracotta roof + ridge + dormer
    add_pitched_roof("Farm_MainRoof", 4.05, 3.55, 1.32, 1.82, (-0.30, -0.15, 0.0), mats["roof"], thickness=0.15, sag=0.14, parent=root)
    add_cyl("Farm_Ridge", 0.10, 3.64, (-0.30, -0.15, 3.22), mats["roof_dark"], rot=(math.radians(90), 0, 0), bevel=0.02, parent=root)

    # Charming side barn / wing on +X
    add_box("Farm_WingBase", (1.45, 2.10, 0.34), (1.72, -0.25, 0.17), mats["cobble"], bevel=0.06, parent=root)
    add_box("Farm_WingBody", (1.35, 1.95, 1.15), (1.72, -0.25, 0.90), mats["timber_light"], bevel=0.035, parent=root)
    add_pitched_roof("Farm_WingRoof", 1.78, 2.40, 0.62, 1.40, (1.72, -0.25, 0.0), mats["roof_dark"], thickness=0.12, sag=0.06, parent=root)

    # Stone chimney
    add_box("Farm_Chimney", (0.52, 0.52, 1.35), (-1.22, -0.82, 2.55), mats["cobble"], bevel=0.06, parent=root)
    add_box("Farm_ChimneyCap", (0.64, 0.64, 0.13), (-1.22, -0.82, 3.24), mats["roof_dark"], bevel=0.03, parent=root)

    # Front covered wooden porch + arched oak door
    add_box("Farm_PorchDeck", (1.55, 0.85, 0.24), (-0.30, 1.62, 0.12), mats["cobble"], bevel=0.045, parent=root)
    for sx in (-0.65, 0.65):
        add_cyl(f"Farm_PorchPost_{sx}", 0.075, 1.24, (-0.30 + sx, 1.92, 0.84), mats["timber"], bevel=0.015, parent=root)
    add_pitched_roof("Farm_PorchRoof", 1.85, 1.10, 0.42, 1.38, (-0.30, 1.65, 0.0), mats["roof"], thickness=0.10, sag=0.04, parent=root)
    add_box("Farm_DoorFrame", (0.88, 0.18, 1.18), (-0.30, 1.28, 0.86), mats["timber"], bevel=0.025, parent=root)
    add_box("Farm_DoorLeaf", (0.72, 0.12, 1.06), (-0.30, 1.30, 0.84), mats["timber_light"], bevel=0.02, parent=root)

    # Warm glowing windows with shutters & flowers
    add_window("Farm_WinFL", (-1.18, 1.26, 1.02), 0.0, mats, root)
    add_window("Farm_WinFR", (0.58, 1.26, 1.02), 0.0, mats, root)
    add_window("Farm_WinTop", (-0.30, 1.26, 2.22), 0.0, mats, root)
    add_window("Farm_WinSide", (-1.96, -0.15, 1.12), -math.pi * 0.5, mats, root)

    # Cozy farm props: golden hay bales, water barrel, wagon wheel
    add_cyl("Farm_Hay1", 0.36, 0.68, (1.68, 1.25, 0.36), mats["hay"], rot=(math.radians(90), 0, math.radians(15)), verts=18, bevel=0.05, parent=root)
    add_cyl("Farm_Hay2", 0.34, 0.64, (2.15, 1.05, 0.34), mats["hay"], rot=(math.radians(90), 0, math.radians(-20)), verts=18, bevel=0.05, parent=root)
    add_cyl("Farm_Hay3", 0.33, 0.62, (1.92, 1.15, 0.88), mats["hay"], rot=(math.radians(90), 0, math.radians(5)), verts=18, bevel=0.05, parent=root)
    add_cyl("Farm_Barrel", 0.24, 0.58, (-1.60, 1.55, 0.29), mats["timber"], verts=18, bevel=0.04, parent=root)
    add_cyl("Farm_BarrelBand", 0.255, 0.06, (-1.60, 1.55, 0.44), mats["iron"], verts=18, bevel=0.01, parent=root)

    # Leaning wooden wagon wheel
    bpy.ops.mesh.primitive_torus_add(major_radius=0.38, minor_radius=0.045, major_segments=24, minor_segments=10, location=(1.02, 1.38, 0.40), rotation=(math.radians(78), 0, math.radians(-12)))
    wheel = bpy.context.active_object
    wheel.name = "Farm_WagonWheel"
    finalize_mesh(wheel, mats["timber"], bevel_width=0.0, smooth=True, uv_scale=0.8)
    wheel.parent = root

    return root


def build_oak_tree(mats):
    """Lush, rounded Settlers-style stylized oak tree (~3.3m tall, smooth curved trunk & puffy layered canopy)."""
    root = bpy.data.objects.new("StylizedOakTree", None)
    bpy.context.collection.objects.link(root)

    # Smooth curved trunk with flared roots via metaball/subsurf loft
    bm = bmesh.new()
    rings = [
        (0.00, 0.40, Vector((0.00, 0.00, 0.00))),
        (0.25, 0.29, Vector((0.02, 0.01, 0.25))),
        (0.65, 0.23, Vector((0.05, -0.02, 0.65))),
        (1.10, 0.20, Vector((0.04, -0.04, 1.10))),
        (1.55, 0.17, Vector((-0.02, 0.02, 1.55))),
        (1.95, 0.11, Vector((-0.04, 0.03, 1.95))),
    ]
    segs = 14
    ring_verts = []
    for ri, (z, r, c) in enumerate(rings):
        verts = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            # Root flare ripples at base
            flare = (1.0 + 0.28 * math.sin(a * 5.0)) if ri == 0 else (1.0 + 0.10 * math.sin(a * 5.0) if ri == 1 else 1.0)
            verts.append(bm.verts.new((c.x + math.cos(a) * r * flare, c.y + math.sin(a) * r * flare, z)))
        ring_verts.append(verts)
    for ri in range(len(ring_verts) - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((ring_verts[ri][s], ring_verts[ri][sn], ring_verts[ri + 1][sn], ring_verts[ri + 1][s]))
    bm.faces.new(list(reversed(ring_verts[0])))
    bm.faces.new(ring_verts[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tmesh = bpy.data.meshes.new("Oak_Trunk")
    bm.to_mesh(tmesh)
    bm.free()
    trunk = bpy.data.objects.new("Oak_Trunk", tmesh)
    bpy.context.collection.objects.link(trunk)
    finalize_mesh(trunk, mats["bark"], bevel_width=0.0, smooth=True, subsurf=1, uv_scale=0.9)
    trunk.parent = root

    # 4 smooth organic boughs
    branch_specs = [
        (Vector((0.02, 0.00, 1.35)), Vector((0.68, 0.35, 1.98)), 0.10, 0.045),
        (Vector((0.00, -0.02, 1.45)), Vector((-0.65, 0.28, 2.05)), 0.10, 0.045),
        (Vector((-0.02, 0.02, 1.50)), Vector((-0.18, -0.72, 2.08)), 0.09, 0.045),
        (Vector((0.02, 0.02, 1.60)), Vector((0.25, -0.50, 2.25)), 0.085, 0.04),
    ]
    for bi, (p0, p1, r0, r1) in enumerate(branch_specs):
        mid = (p0 + p1) * 0.5
        d = p1 - p0
        bobj = add_cyl(f"Oak_Branch_{bi}", (r0 + r1) * 0.5, d.length, mid, mats["bark"], verts=12, bevel=0.015, parent=root)
        bobj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()

    # Lush puffy rounded canopy clusters (billowy Settlers oak look)
    rng = random.Random(42)
    lobes = [
        ((0.00, 0.00, 2.58), (0.98, 0.94, 0.78), "foliage_sun"),
        ((0.76, 0.36, 2.15), (0.74, 0.70, 0.58), "foliage"),
        ((-0.74, 0.32, 2.22), (0.76, 0.72, 0.60), "foliage"),
        ((-0.18, -0.76, 2.18), (0.72, 0.68, 0.58), "foliage"),
        ((0.36, -0.58, 2.38), (0.68, 0.64, 0.55), "foliage_sun"),
        ((0.55, 0.62, 2.48), (0.62, 0.58, 0.52), "foliage_sun"),
        ((-0.55, -0.45, 2.42), (0.66, 0.64, 0.54), "foliage"),
        ((0.05, 0.55, 2.02), (0.62, 0.60, 0.48), "foliage"),
        ((0.00, 0.05, 3.05), (0.62, 0.58, 0.46), "foliage_sun"),
    ]
    for li, (pos, sc, mkey) in enumerate(lobes):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0, location=pos)
        lobe = bpy.context.active_object
        lobe.name = f"Oak_Crown_{li}"
        for v in lobe.data.vertices:
            # Gentle organic pillowy bumps (never spiky!)
            bump = 1.0 + 0.09 * math.sin(v.co.x * 4.2 + li) * math.cos(v.co.y * 4.0) + 0.06 * math.sin(v.co.z * 5.0 + li)
            v.co.x *= sc[0] * bump
            v.co.y *= sc[1] * bump
            v.co.z *= sc[2] * bump
        finalize_mesh(lobe, mats[mkey], bevel_width=0.0, smooth=True, subsurf=1, uv_scale=0.85)
        lobe.parent = root

    return root


def build_carrier_figure(mats):
    """Charming, rounded Settlers-style medieval carrier figure (~1.12m tall) with wooden backpack & logs."""
    root = bpy.data.objects.new("CarrierFigure", None)
    bpy.context.collection.objects.link(root)

    # Cuffed leather boots
    for sx in (-0.11, 0.11):
        add_sphere(f"Car_Boot_{sx}", 0.09, (sx, 0.03, 0.065), mats["leather"], scale=(0.88, 1.32, 0.72), parent=root)
        add_cyl(f"Car_Leg_{sx}", 0.068, 0.28, (sx, 0.0, 0.22), mats["trousers"], verts=16, bevel=0.02, parent=root)

    # Rounded medieval tunic torso + flared hem + leather belt + brass buckle
    add_sphere("Car_Torso", 0.22, (0.0, 0.0, 0.54), mats["tunic"], scale=(1.06, 0.84, 1.25), parent=root)
    add_cyl("Car_TunicSkirt", 0.205, 0.16, (0.0, 0.0, 0.36), mats["tunic"], verts=20, bevel=0.035, parent=root)
    add_cyl("Car_Belt", 0.215, 0.065, (0.0, 0.0, 0.43), mats["leather"], verts=20, bevel=0.015, parent=root)
    add_box("Car_Buckle", (0.08, 0.04, 0.075), (0.0, 0.205, 0.43), mats["brass"], bevel=0.012, parent=root)

    # Rounded arms & hands (slightly bent as if holding backpack straps)
    for sx in (-1, 1):
        add_sphere(f"Car_Shoulder_{sx}", 0.085, (sx * 0.23, 0.0, 0.68), mats["tunic"], parent=root)
        add_cyl(f"Car_UpperArm_{sx}", 0.062, 0.22, (sx * 0.26, 0.03, 0.56), mats["tunic"], rot=(math.radians(-18), sx * math.radians(14), 0), verts=16, bevel=0.02, parent=root)
        add_cyl(f"Car_ForeArm_{sx}", 0.052, 0.18, (sx * 0.23, 0.13, 0.47), mats["tunic"], rot=(math.radians(-68), sx * math.radians(-12), 0), verts=16, bevel=0.02, parent=root)
        add_sphere(f"Car_Hand_{sx}", 0.055, (sx * 0.19, 0.21, 0.46), mats["skin"], parent=root)

    # Neck & friendly rounded Settlers head
    add_cyl("Car_Neck", 0.065, 0.09, (0.0, 0.0, 0.78), mats["skin"], verts=16, bevel=0.015, parent=root)
    add_sphere("Car_Head", 0.165, (0.0, 0.01, 0.92), mats["skin"], scale=(0.96, 1.0, 1.06), parent=root)
    add_sphere("Car_Nose", 0.034, (0.0, 0.175, 0.91), mats["skin"], scale=(0.9, 1.15, 0.95), parent=root)
    for sx in (-1, 1):
        add_sphere(f"Car_Ear_{sx}", 0.036, (sx * 0.155, 0.0, 0.91), mats["skin"], scale=(0.6, 0.9, 1.1), parent=root)
        add_sphere(f"Car_Eye_{sx}", 0.022, (sx * 0.055, 0.152, 0.95), mats["eye"], parent=root)

    # Warm hair & tilted Alpine felt cap with golden feather
    add_sphere("Car_Hair", 0.170, (0.0, -0.025, 0.95), mats["hair"], scale=(1.0, 0.98, 0.88), parent=root)
    add_cyl("Car_HatBrim", 0.215, 0.036, (0.0, -0.01, 1.03), mats["leather"], rot=(math.radians(-10), math.radians(6), 0), verts=24, bevel=0.012, parent=root)
    add_sphere("Car_HatCrown", 0.155, (0.0, -0.02, 1.07), mats["tunic"], scale=(1.0, 1.05, 0.72), parent=root)
    add_box("Car_Feather", (0.025, 0.06, 0.15), (0.14, 0.02, 1.13), mats["flower_gold"], rot=(math.radians(-18), math.radians(28), 0), bevel=0.008, parent=root)

    # Wooden carrying frame (Kraxe) on back loaded with split logs
    add_box("Car_KraxeBack", (0.28, 0.05, 0.36), (0.0, -0.20, 0.58), mats["timber"], bevel=0.015, parent=root)
    add_box("Car_KraxeShelf", (0.30, 0.22, 0.05), (0.0, -0.29, 0.43), mats["timber"], bevel=0.015, parent=root)
    for row in range(2):
        for col in range(3):
            add_cyl(f"Car_Log_{row}_{col}", 0.048, 0.34, (-0.08 + col * 0.08, -0.29 - row * 0.065, 0.51 + row * 0.08), mats["timber_light"] if col % 2 else mats["bark"], rot=(0, math.radians(90), 0), verts=14, bevel=0.01, parent=root)

    return root


def build_turmuhr(mats):
    """Ornate medieval brass-and-oak town clock face (res://turmuhr.glb, facing +Z in Blender -> rotated +X 90deg in Godot)."""
    root = bpy.data.objects.new("Turmuhr", None)
    bpy.context.collection.objects.link(root)

    # Outer oak backing & beveled brass bezel
    add_cyl("Clock_Backing", 0.48, 0.10, (0, 0, 0.0), mats["timber"], verts=32, bevel=0.025, parent=root)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.055, major_segments=36, minor_segments=14, location=(0, 0, 0.055))
    rim = bpy.context.active_object
    rim.name = "Clock_BrassRim"
    finalize_mesh(rim, mats["brass"], bevel_width=0.0, smooth=True, uv_scale=1.0)
    rim.parent = root

    # Warm ivory dial face
    add_cyl("Clock_Dial", 0.41, 0.04, (0, 0, 0.05), mats["ivory"], verts=32, bevel=0.01, parent=root)

    # 12 golden hour markers
    for i in range(12):
        a = i * (2.0 * math.pi / 12.0)
        is_card = (i % 3 == 0)
        add_box(f"Clock_Tick_{i}", (0.032 if is_card else 0.018, 0.085 if is_card else 0.055, 0.022), (math.sin(a) * 0.33, math.cos(a) * 0.33, 0.075), mats["brass"], rot=(0, 0, -a), bevel=0.005, parent=root)

    # Sculpted dark-iron hands (pointing to ~10:10)
    add_box("Clock_HourHand", (0.032, 0.22, 0.018), (-0.065, 0.065, 0.09), mats["iron"], rot=(0, 0, math.radians(48)), bevel=0.005, parent=root)
    add_box("Clock_MinHand", (0.022, 0.31, 0.018), (0.095, 0.085, 0.105), mats["iron"], rot=(0, 0, math.radians(-48)), bevel=0.005, parent=root)
    add_sphere("Clock_CenterPin", 0.042, (0, 0, 0.105), mats["brass"], parent=root)

    return root


def export_glb(root_obj, out_path):
    bpy.ops.object.select_all(action="DESELECT")
    to_sel = [root_obj]
    def gather(o):
        for c in o.children:
            to_sel.append(c)
            gather(c)
    gather(root_obj)
    for o in to_sel:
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
        export_image_format="AUTO",
    )
    print(f"Exported GLB: {out_path} ({os.path.getsize(out_path)} bytes)")


def render_preview(out_png, cam_loc, target, lens=46.0, ground_radius=6.0, mats=None):
    scene = bpy.context.scene
    # Add soft sunlit meadow pedestal disc so previews show warm bounce & soft shadows
    ground = None
    if mats is not None and ground_radius > 0:
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=ground_radius, depth=0.16, location=(target[0], target[1], -0.08))
        ground = bpy.context.active_object
        ground.name = "PreviewGround"
        finalize_mesh(ground, mats["meadow"], bevel_width=0.04, bevel_segs=3, smooth=True, uv_scale=0.35)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = cam_loc
    direction = Vector(target) - Vector(cam_loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"Rendered preview: {out_png}")

    bpy.data.objects.remove(cam_obj, do_unlink=True)
    if ground is not None:
        bpy.data.objects.remove(ground, do_unlink=True)


def run_single(builder_fn, glb_path, preview_png, cam_loc, target, lens=46.0, ground_r=6.0, rot_preview=None):
    clear_scene()
    setup_world_and_lights()
    mats = get_materials()
    root = builder_fn(mats)
    export_glb(root, glb_path)
    if rot_preview is not None:
        root.rotation_euler = rot_preview
        root.location.z = 0.52
    render_preview(preview_png, cam_loc, target, lens=lens, ground_radius=ground_r, mats=mats)


def run_diorama():
    """Render a warm sunlit village diorama showcasing all style-proof assets together."""
    clear_scene()
    setup_world_and_lights(sun_rot=(math.radians(46), math.radians(12), math.radians(-42)))
    mats = get_materials()

    # Rolling green hill ground
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=40, y_subdivisions=40, size=24.0, location=(0, 0, 0))
    hill = bpy.context.active_object
    hill.name = "DioramaHill"
    for v in hill.data.vertices:
        d = math.hypot(v.co.x, v.co.y)
        # Keep center flat for buildings, gently roll outer hills
        roll = max(0.0, (d - 4.8) / 7.5)
        v.co.z = 0.45 * roll * math.sin(v.co.x * 0.45 + 0.5) * math.cos(v.co.y * 0.40) + 0.25 * roll * roll
    finalize_mesh(hill, mats["meadow"], bevel_width=0.0, smooth=True, uv_scale=0.35)

    farm = build_farmhouse(mats)
    farm.location = (-2.6, -1.2, 0.0)
    farm.rotation_euler = (0, 0, math.radians(-18))

    hut = build_woodcutter_hut(mats)
    hut.location = (2.7, -0.6, 0.0)
    hut.rotation_euler = (0, 0, math.radians(24))

    tree1 = build_oak_tree(mats)
    tree1.location = (-0.3, -3.5, 0.0)
    tree1.scale = (1.15, 1.15, 1.15)

    tree2 = build_oak_tree(mats)
    tree2.location = (4.8, -2.8, 0.0)
    tree2.rotation_euler = (0, 0, math.radians(110))
    tree2.scale = (0.95, 0.95, 0.95)

    carrier = build_carrier_figure(mats)
    carrier.location = (0.5, 1.9, 0.0)
    carrier.rotation_euler = (0, 0, math.radians(-30))

    render_preview(
        os.path.join(PREVIEW_DIR, "preview_village_diorama.png"),
        cam_loc=(0.8, 9.8, 5.4),
        target=(0.2, -0.3, 1.1),
        lens=44.0,
        ground_radius=0.0,
        mats=None,
    )


if __name__ == "__main__":
    run_single(
        build_woodcutter_hut,
        os.path.join(PROJ_DIR, "assets_m8", "alpine", "wood.glb"),
        os.path.join(PREVIEW_DIR, "preview_woodcutter_hut.png"),
        cam_loc=(4.6, 5.4, 3.2),
        target=(0.1, 0.1, 1.05),
        lens=48.0,
        ground_r=4.6,
    )
    run_single(
        build_farmhouse,
        os.path.join(PROJ_DIR, "assets_m8", "alpine", "farm.glb"),
        os.path.join(PREVIEW_DIR, "preview_farmhouse.png"),
        cam_loc=(5.4, 6.2, 3.9),
        target=(0.1, 0.0, 1.35),
        lens=48.0,
        ground_r=5.4,
    )
    run_single(
        build_oak_tree,
        os.path.join(PROJ_DIR, "assets_m8", "nature", "oak_tree.glb"),
        os.path.join(PREVIEW_DIR, "preview_oak_tree.png"),
        cam_loc=(4.3, 5.4, 2.6),
        target=(0.0, 0.0, 1.75),
        lens=48.0,
        ground_r=3.2,
    )
    run_single(
        build_carrier_figure,
        os.path.join(PROJ_DIR, "assets_m8", "characters", "carrier.glb"),
        os.path.join(PREVIEW_DIR, "preview_carrier.png"),
        cam_loc=(1.35, 1.85, 1.15),
        target=(0.0, 0.0, 0.60),
        lens=52.0,
        ground_r=1.2,
    )
    run_single(
        build_turmuhr,
        os.path.join(PROJ_DIR, "turmuhr.glb"),
        os.path.join(PREVIEW_DIR, "preview_turmuhr.png"),
        cam_loc=(0.65, 1.95, 0.85),
        target=(0.0, 0.0, 0.52),
        lens=50.0,
        ground_r=1.0,
        rot_preview=(math.radians(-90), 0, 0),
    )
    run_diorama()
    print("ALL_BLENDER_ASSETS_DONE")
