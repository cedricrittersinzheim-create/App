import os
import math
import numpy as np
import bpy

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX_DIR = os.path.join(os.path.dirname(__file__), "textures")
os.makedirs(TEX_DIR, exist_ok=True)


def save_image(arr: np.ndarray, path: str, file_format: str = "PNG"):
    """Save HxWx3 or HxWx4 float32 [0..1] array using Blender's image writer."""
    h, w = arr.shape[:2]
    if arr.shape[2] == 3:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = np.clip(arr, 0.0, 1.0)
    else:
        rgba = np.clip(arr, 0.0, 1.0).astype(np.float32)
    # Blender images are bottom-to-top
    rgba_flip = np.flipud(rgba)
    img = bpy.data.images.new(name=os.path.basename(path), width=w, height=h, alpha=(file_format == "PNG"))
    img.pixels.foreach_set(rgba_flip.ravel())
    img.filepath_raw = path
    img.file_format = file_format
    if file_format == "JPEG":
        bpy.context.scene.render.image_settings.quality = 92
    img.save()
    bpy.data.images.remove(img)
    print(f"Saved {path} ({w}x{h})")


def tileable_noise(h: int, w: int, freq: int, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    y = np.linspace(0, freq, h, endpoint=False)
    x = np.linspace(0, freq, w, endpoint=False)
    yi = np.floor(y).astype(int) % freq
    xi = np.floor(x).astype(int) % freq
    yf = (y - np.floor(y)).astype(np.float32)
    xf = (x - np.floor(x)).astype(np.float32)
    # Quintic smoothstep
    sy = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
    sx = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
    y1 = (yi + 1) % freq
    x1 = (xi + 1) % freq
    c00 = grid[np.ix_(yi, xi)]
    c10 = grid[np.ix_(yi, x1)]
    c01 = grid[np.ix_(y1, xi)]
    c11 = grid[np.ix_(y1, x1)]
    top = c00 * (1 - sx[None, :]) + c10 * sx[None, :]
    bot = c01 * (1 - sx[None, :]) + c11 * sx[None, :]
    return top * (1 - sy[:, None]) + bot * sy[:, None]


def fbm(h: int, w: int, base_freq: int = 4, octaves: int = 4, seed: int = 1) -> np.ndarray:
    out = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    freq = base_freq
    for o in range(octaves):
        out += tileable_noise(h, w, freq, seed + o * 37) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return out / norm


def height_to_normal(height: np.ndarray, strength: float = 3.0) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -gx
    ny = gy
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    out = np.stack([nx / length * 0.5 + 0.5, ny / length * 0.5 + 0.5, nz / length * 0.5 + 0.5], axis=-1)
    return out


def make_roof_tiles(size: int = 512):
    rows, cols = 10, 8
    y = np.linspace(0, rows, size, endpoint=False)[:, None]
    x = np.linspace(0, cols, size, endpoint=False)[None, :]
    row_i = np.floor(y).astype(int)
    x_shift = x + (row_i % 2) * 0.5
    col_i = np.floor(x_shift).astype(int) % cols
    fy = y - np.floor(y)
    fx = x_shift - np.floor(x_shift)

    # Rounded overlapping beaver-tail / terracotta shingles
    arch = np.sqrt(np.clip(1.0 - ((fx - 0.5) * 1.92) ** 2, 0.0, 1.0))
    seam_x = np.clip(np.minimum(fx, 1.0 - fx) * 14.0, 0.0, 1.0)
    lip_y = np.clip(fy * 10.0, 0.0, 1.0)
    h = (0.35 + 0.45 * arch + 0.25 * (1.0 - fy)) * seam_x * lip_y
    n1 = fbm(size, size, 8, 4, seed=101)
    h = h + (n1 - 0.5) * 0.08

    # Per-tile warm terracotta color variation
    rng = np.random.default_rng(42)
    tile_var = rng.uniform(-0.08, 0.08, size=(rows, cols))
    tv = tile_var[row_i % rows, col_i % cols]
    base_r = 0.64 + tv * 1.1 + (n1 - 0.5) * 0.08
    base_g = 0.25 + tv * 0.6 + (n1 - 0.5) * 0.05
    base_b = 0.14 + tv * 0.3 + (n1 - 0.5) * 0.04
    ao = 0.62 + 0.38 * seam_x * lip_y
    albedo = np.stack([base_r * ao, base_g * ao, base_b * ao], axis=-1)
    normal = height_to_normal(h, strength=5.5)
    rough = np.repeat((0.68 + 0.18 * (1.0 - ao) + (n1 - 0.5) * 0.10)[:, :, None], 3, axis=-1)

    save_image(albedo, os.path.join(TEX_DIR, "roof_terracotta_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "roof_terracotta_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "roof_terracotta_rough.png"))
    # Also export as res://ziegel_normal.png required by m8_buildings.gd:292
    save_image(normal, os.path.join(PROJ_DIR, "ziegel_normal.png"))


def make_plaster(size: int = 512):
    n_big = fbm(size, size, 4, 4, seed=201)
    n_fine = fbm(size, size, 24, 3, seed=202)
    h = n_big * 0.6 + n_fine * 0.4
    albedo = np.stack([
        0.87 + (n_big - 0.5) * 0.09 + (n_fine - 0.5) * 0.04,
        0.80 + (n_big - 0.5) * 0.08 + (n_fine - 0.5) * 0.04,
        0.67 + (n_big - 0.5) * 0.07 + (n_fine - 0.5) * 0.03,
    ], axis=-1)
    normal = height_to_normal(h, strength=2.2)
    rough = np.repeat((0.82 + (n_fine - 0.5) * 0.12)[:, :, None], 3, axis=-1)
    save_image(albedo, os.path.join(TEX_DIR, "plaster_warm_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "plaster_warm_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "plaster_warm_rough.png"))


def make_timber(size: int = 512):
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = fbm(size, size, 4, 3, seed=301)
    grain = 0.5 + 0.5 * np.sin((x * 28.0 + warp * 3.5) * 2.0 * math.pi)
    fine = fbm(size, size, 16, 3, seed=302)
    h = grain * 0.55 + fine * 0.45
    albedo = np.stack([
        0.34 + grain * 0.11 + (fine - 0.5) * 0.06,
        0.20 + grain * 0.07 + (fine - 0.5) * 0.04,
        0.10 + grain * 0.04 + (fine - 0.5) * 0.03,
    ], axis=-1)
    normal = height_to_normal(h, strength=3.0)
    rough = np.repeat((0.72 + (1.0 - grain) * 0.14)[:, :, None], 3, axis=-1)
    save_image(albedo, os.path.join(TEX_DIR, "timber_oak_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "timber_oak_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "timber_oak_rough.png"))


def make_cobble(size: int = 512):
    rows, cols = 6, 6
    y = np.linspace(0, rows, size, endpoint=False)[:, None]
    x = np.linspace(0, cols, size, endpoint=False)[None, :]
    row_i = np.floor(y).astype(int)
    x_s = x + (row_i % 2) * 0.48
    col_i = np.floor(x_s).astype(int) % cols
    fy = y - np.floor(y)
    fx = x_s - np.floor(x_s)
    dx = np.abs(fx - 0.5) * 2.0
    dy = np.abs(fy - 0.5) * 2.0
    stone_mask = np.clip(1.0 - (dx ** 3.2 + dy ** 3.2), 0.0, 1.0)
    n = fbm(size, size, 12, 4, seed=401)
    h = np.sqrt(stone_mask) * 0.85 + n * 0.15
    rng = np.random.default_rng(77)
    svar = rng.uniform(-0.09, 0.09, size=(rows, cols))[row_i % rows, col_i % cols]
    mortar = np.clip(stone_mask * 3.5, 0.0, 1.0)
    r = (0.48 + svar + (n - 0.5) * 0.09) * mortar + 0.34 * (1 - mortar)
    g = (0.45 + svar * 0.9 + (n - 0.5) * 0.08) * mortar + 0.32 * (1 - mortar)
    b = (0.40 + svar * 0.8 + (n - 0.5) * 0.07) * mortar + 0.28 * (1 - mortar)
    albedo = np.stack([r, g, b], axis=-1)
    normal = height_to_normal(h, strength=6.0)
    rough = np.repeat((0.76 + (1 - mortar) * 0.18)[:, :, None], 3, axis=-1)
    save_image(albedo, os.path.join(TEX_DIR, "cobble_stone_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "cobble_stone_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "cobble_stone_rough.png"))


def make_bark(size: int = 512):
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    warp = fbm(size, size, 6, 4, seed=501)
    furrows = 0.5 + 0.5 * np.sin((x * 18.0 + warp * 2.8) * 2.0 * math.pi)
    fine = fbm(size, size, 20, 3, seed=502)
    h = furrows * 0.65 + fine * 0.35
    albedo = np.stack([
        0.25 + furrows * 0.12 + (fine - 0.5) * 0.05,
        0.17 + furrows * 0.09 + (fine - 0.5) * 0.04,
        0.10 + furrows * 0.05 + (fine - 0.5) * 0.03,
    ], axis=-1)
    normal = height_to_normal(h, strength=5.0)
    rough = np.repeat((0.86 + (1 - furrows) * 0.10)[:, :, None], 3, axis=-1)
    save_image(albedo, os.path.join(TEX_DIR, "bark_oak_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "bark_oak_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "bark_oak_rough.png"))


def make_foliage(size: int = 512):
    n1 = fbm(size, size, 6, 4, seed=601)
    n2 = fbm(size, size, 24, 3, seed=602)
    h = n1 * 0.5 + n2 * 0.5
    albedo = np.stack([
        0.24 + n1 * 0.22 + (n2 - 0.5) * 0.08,
        0.46 + n1 * 0.24 + (n2 - 0.5) * 0.10,
        0.13 + n1 * 0.10 + (n2 - 0.5) * 0.05,
    ], axis=-1)
    normal = height_to_normal(h, strength=3.5)
    rough = np.repeat((0.68 + (1 - n2) * 0.16)[:, :, None], 3, axis=-1)
    save_image(albedo, os.path.join(TEX_DIR, "foliage_leaf_albedo.png"))
    save_image(normal, os.path.join(TEX_DIR, "foliage_leaf_normal.png"))
    save_image(rough, os.path.join(TEX_DIR, "foliage_leaf_rough.png"))


def make_cloth_and_hay(size: int = 256):
    y = np.linspace(0, 64, size, endpoint=False)[:, None]
    x = np.linspace(0, 64, size, endpoint=False)[None, :]
    weave = 0.5 + 0.25 * np.sin(x * math.pi) + 0.25 * np.sin(y * math.pi)
    n = fbm(size, size, 8, 3, seed=701)
    h = weave * 0.5 + n * 0.5
    # Cloth (neutral light so tintable, or warm forest green)
    albedo_c = np.stack([
        0.22 + weave * 0.06 + (n - 0.5) * 0.05,
        0.42 + weave * 0.08 + (n - 0.5) * 0.06,
        0.20 + weave * 0.05 + (n - 0.5) * 0.04,
    ], axis=-1)
    save_image(albedo_c, os.path.join(TEX_DIR, "cloth_tunic_albedo.png"))
    save_image(height_to_normal(h, strength=2.2), os.path.join(TEX_DIR, "cloth_tunic_normal.png"))
    save_image(np.repeat((0.84 + (1 - weave) * 0.08)[:, :, None], 3, axis=-1), os.path.join(TEX_DIR, "cloth_tunic_rough.png"))

    # Golden hay
    straw = 0.5 + 0.5 * np.sin((x * 1.4 + n * 6.0) * math.pi)
    albedo_h = np.stack([
        0.78 + straw * 0.12 + (n - 0.5) * 0.08,
        0.64 + straw * 0.10 + (n - 0.5) * 0.07,
        0.26 + straw * 0.06 + (n - 0.5) * 0.05,
    ], axis=-1)
    save_image(albedo_h, os.path.join(TEX_DIR, "hay_straw_albedo.png"))
    save_image(height_to_normal(straw * 0.6 + n * 0.4, strength=3.5), os.path.join(TEX_DIR, "hay_straw_normal.png"))
    save_image(np.repeat((0.85 + (1 - straw) * 0.10)[:, :, None], 3, axis=-1), os.path.join(TEX_DIR, "hay_straw_rough.png"))


def make_bridge_backdrop(w: int = 1280, h: int = 720):
    """Original warm painted sunlit river valley & stone bridge backdrop (>= 1030x691 for menu_m7.gd)."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h  # 0 top, 1 bottom

    # Warm sunlit Settlers-style sky gradient
    sky_top = np.array([0.36, 0.62, 0.86], dtype=np.float32)
    sky_hor = np.array([0.96, 0.86, 0.67], dtype=np.float32)
    t_sky = np.clip(v / 0.58, 0.0, 1.0) ** 0.85
    img = sky_top * (1 - t_sky[:, :, None]) + sky_hor * t_sky[:, :, None]

    # Soft sun glow
    sun_d = np.sqrt(((u - 0.72) * 1.6) ** 2 + (v - 0.24) ** 2)
    sun_glow = np.exp(-sun_d * 5.0)[:, :, None]
    img += sun_glow * np.array([0.45, 0.36, 0.18], dtype=np.float32)

    # Distant rolling alpine hills
    hill1 = 0.44 + 0.055 * np.sin(u * 5.2 + 0.6) + 0.025 * np.sin(u * 13.0)
    mask1 = (v > hill1)[:, :, None]
    img = np.where(mask1, np.array([0.42, 0.56, 0.48], dtype=np.float32), img)

    hill2 = 0.52 + 0.045 * np.sin(u * 6.8 + 2.4) + 0.02 * np.cos(u * 15.0)
    mask2 = (v > hill2)[:, :, None]
    img = np.where(mask2, np.array([0.33, 0.50, 0.30], dtype=np.float32), img)

    # Shimmering river below v > 0.63
    river_mask = v > 0.63
    t_riv = np.clip((v - 0.63) / 0.37, 0.0, 1.0)
    riv_col = np.array([0.24, 0.52, 0.60]) * (1 - t_riv[:, :, None]) + np.array([0.14, 0.34, 0.44]) * t_riv[:, :, None]
    ripple = 0.04 * np.sin(u * 65.0 + v * 120.0) * np.exp(-((u - 0.72) * 3.0) ** 2)
    riv_col = riv_col + ripple[:, :, None] + np.exp(-((u - 0.72) * 4.5) ** 2)[:, :, None] * np.array([0.22, 0.18, 0.08])
    img = np.where(river_mask[:, :, None], riv_col, img)

    # Warm stone arch bridge silhouette across mid-ground
    deck_top = 0.565 + 0.018 * ((u - 0.5) * 2.0) ** 2
    deck_bot = 0.665
    in_bridge = (v >= deck_top) & (v <= deck_bot)
    # 3 rounded arches cut out
    for cx in [0.28, 0.50, 0.72]:
        arch_r = np.sqrt(((u - cx) / 0.085) ** 2 + ((v - 0.665) / 0.068) ** 2)
        in_bridge = in_bridge & ~((arch_r < 1.0) & (v > 0.595))
    stone_shade = 0.85 + 0.15 * np.sin(u * 90.0) * np.cos(v * 60.0)
    bridge_col = np.array([0.62, 0.53, 0.42], dtype=np.float32) * stone_shade[:, :, None]
    img = np.where(in_bridge[:, :, None], bridge_col, img)

    save_image(np.clip(img, 0.0, 1.0), os.path.join(PROJ_DIR, "bridge.jpg"), file_format="JPEG")


if __name__ == "__main__":
    make_roof_tiles(512)
    make_plaster(512)
    make_timber(512)
    make_cobble(512)
    make_bark(512)
    make_foliage(512)
    make_cloth_and_hay(256)
    make_bridge_backdrop(1280, 720)
    print("ALL_TEXTURES_DONE")
