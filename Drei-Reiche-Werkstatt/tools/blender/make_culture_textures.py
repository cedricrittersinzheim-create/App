import os, math
import numpy as np
import bpy

TEX_DIR = os.path.join(os.path.dirname(__file__), "textures_v2")
os.makedirs(TEX_DIR, exist_ok=True)


def save_img(arr: np.ndarray, path: str, fmt: str = "JPEG"):
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(arr, 0.0, 1.0)
    img = bpy.data.images.new(name=os.path.basename(path), width=w, height=h, alpha=(fmt == "PNG"))
    img.pixels.foreach_set(np.flipud(rgba).ravel())
    img.filepath_raw = path
    img.file_format = fmt
    if fmt == "JPEG":
        bpy.context.scene.render.image_settings.quality = 85
    img.save()
    bpy.data.images.remove(img)


def tile_noise(h, w, freq, seed=0):
    rng = np.random.default_rng(seed)
    g = rng.random((freq, freq), dtype=np.float32)
    y = np.linspace(0, freq, h, endpoint=False)
    x = np.linspace(0, freq, w, endpoint=False)
    yi, xi = np.floor(y).astype(int) % freq, np.floor(x).astype(int) % freq
    yf, xf = (y - np.floor(y)).astype(np.float32), (x - np.floor(x)).astype(np.float32)
    sy = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
    sx = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
    y1, x1 = (yi + 1) % freq, (xi + 1) % freq
    top = g[np.ix_(yi, xi)] * (1 - sx[None, :]) + g[np.ix_(yi, x1)] * sx[None, :]
    bot = g[np.ix_(y1, xi)] * (1 - sx[None, :]) + g[np.ix_(y1, x1)] * sx[None, :]
    return top * (1 - sy[:, None]) + bot * sy[:, None]


def fbm(h, w, base=4, octs=4, seed=1):
    out = np.zeros((h, w), dtype=np.float32)
    amp, norm, freq = 1.0, 0.0, base
    for o in range(octs):
        out += tile_noise(h, w, freq, seed + o * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return out / norm


def to_normal(h, strength=3.5):
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    nx, ny, nz = -gx, gy, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    return np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)


def make_roof(name, rgb, seed, size=256):
    rows, cols = 8, 6
    y = np.linspace(0, rows, size, endpoint=False)[:, None]
    x = np.linspace(0, cols, size, endpoint=False)[None, :]
    ri = np.floor(y).astype(int)
    xs = x + (ri % 2) * 0.5
    ci = np.floor(xs).astype(int) % cols
    fy, fx = y - np.floor(y), xs - np.floor(xs)
    arch = np.sqrt(np.clip(1.0 - ((fx - 0.5) * 1.9) ** 2, 0.0, 1.0))
    sx = np.clip(np.minimum(fx, 1.0 - fx) * 12.0, 0.0, 1.0)
    ly = np.clip(fy * 9.0, 0.0, 1.0)
    n = fbm(size, size, 8, 3, seed)
    h = (0.35 + 0.45 * arch + 0.22 * (1.0 - fy)) * sx * ly + (n - 0.5) * 0.08
    rng = np.random.default_rng(seed + 5)
    tv = rng.uniform(-0.07, 0.07, size=(rows, cols))[ri % rows, ci % cols]
    ao = 0.65 + 0.35 * sx * ly
    alb = np.stack([(rgb[c] + tv + (n - 0.5) * 0.06) * ao for c in range(3)], axis=-1)
    save_img(alb, os.path.join(TEX_DIR, f"{name}_albedo.jpg"), "JPEG")
    save_img(to_normal(h, 4.5), os.path.join(TEX_DIR, f"{name}_normal.jpg"), "JPEG")


def make_wall(name, rgb, brick_mode, seed, size=256):
    n1 = fbm(size, size, 4, 4, seed)
    n2 = fbm(size, size, 16, 3, seed + 17)
    if brick_mode:
        rows, cols = 8, 4
        y = np.linspace(0, rows, size, endpoint=False)[:, None]
        x = np.linspace(0, cols, size, endpoint=False)[None, :]
        ri = np.floor(y).astype(int)
        xs = x + (ri % 2) * 0.5
        ci = np.floor(xs).astype(int) % cols
        fy, fx = y - np.floor(y), xs - np.floor(xs)
        mx = np.clip(np.minimum(fx, 1.0 - fx) * 16.0, 0.0, 1.0)
        my = np.clip(np.minimum(fy, 1.0 - fy) * 12.0, 0.0, 1.0)
        mask = mx * my
        rng = np.random.default_rng(seed + 9)
        sv = rng.uniform(-0.06, 0.06, size=(rows, cols))[ri % rows, ci % cols]
        h = mask * 0.7 + n2 * 0.3
        alb = np.stack([
            (rgb[c] + sv + (n1 - 0.5) * 0.07) * mask + (rgb[c] * 0.74) * (1.0 - mask)
            for c in range(3)
        ], axis=-1)
        save_img(alb, os.path.join(TEX_DIR, f"{name}_albedo.jpg"), "JPEG")
        save_img(to_normal(h, 4.0), os.path.join(TEX_DIR, f"{name}_normal.jpg"), "JPEG")
    else:
        h = n1 * 0.6 + n2 * 0.4
        alb = np.stack([rgb[c] + (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.04 for c in range(3)], axis=-1)
        save_img(alb, os.path.join(TEX_DIR, f"{name}_albedo.jpg"), "JPEG")
        save_img(to_normal(h, 2.0), os.path.join(TEX_DIR, f"{name}_normal.jpg"), "JPEG")


def make_wood(name, rgb, seed, size=256):
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    w = fbm(size, size, 4, 3, seed)
    g = 0.5 + 0.5 * np.sin((x * 22.0 + w * 3.0) * 2.0 * math.pi)
    f = fbm(size, size, 12, 3, seed + 13)
    h = g * 0.6 + f * 0.4
    alb = np.stack([rgb[c] * (0.82 + 0.32 * g) + (f - 0.5) * 0.04 for c in range(3)], axis=-1)
    save_img(alb, os.path.join(TEX_DIR, f"{name}_albedo.jpg"), "JPEG")
    save_img(to_normal(h, 2.8), os.path.join(TEX_DIR, f"{name}_normal.jpg"), "JPEG")


if __name__ == "__main__":
    # Alpine: warm terracotta roof, cream lime plaster, oak timber, warm cobble
    make_roof("alpine_roof", (0.68, 0.27, 0.15), 10)
    make_wall("alpine_wall", (0.88, 0.81, 0.68), False, 11)
    make_wood("alpine_timber", (0.38, 0.22, 0.11), 12)
    make_wall("alpine_stone", (0.50, 0.47, 0.42), True, 13)

    # Highland: deep slate blue-purple roof, sturdy grey-granite stone walls, dark pine timber
    make_roof("highland_roof", (0.28, 0.27, 0.36), 20)
    make_wall("highland_wall", (0.56, 0.57, 0.60), True, 21)
    make_wood("highland_timber", (0.26, 0.18, 0.13), 22)
    make_wall("highland_stone", (0.42, 0.44, 0.48), True, 23)

    # River: teal-turquoise ceramic roof, warm sandstone/ochre clay brick walls, cedar timber
    make_roof("river_roof", (0.17, 0.42, 0.50), 30)
    make_wall("river_wall", (0.82, 0.63, 0.43), True, 31)
    make_wood("river_timber", (0.45, 0.27, 0.14), 32)
    make_wall("river_stone", (0.66, 0.55, 0.40), True, 33)

    # Shared accents
    make_wood("hay", (0.82, 0.68, 0.28), 40)
    make_wall("rock_ore", (0.38, 0.37, 0.36), False, 41)
    print("CULTURE_TEXTURES_DONE")
