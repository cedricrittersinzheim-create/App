import os, struct, zlib, shutil, hashlib
import numpy as np

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PREV_SRC = "/workspace/App-grafik-previews"


def write_png_rgb(path: str, rgb_u8: np.ndarray):
    h, w, _ = rgb_u8.shape
    raw = b"".join(b"\x00" + rgb_u8[y].tobytes() for y in range(h))
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def palette_for_name(rel_path: str):
    low = rel_path.lower()
    if "roof" in low or "slate" in low:
        if "highland" in low or "slate" in low:
            base = (0.30, 0.29, 0.38)
        elif "river" in low:
            base = (0.18, 0.44, 0.52)
        else:
            base = (0.68, 0.28, 0.16)
        pattern = "tile"
    elif "thatch" in low or "straw" in low or "hay" in low:
        base = (0.76, 0.62, 0.28)
        pattern = "grain"
    elif "timber" in low or "wood" in low:
        base = (0.36, 0.22, 0.12) if "highland" not in low else (0.26, 0.19, 0.14)
        pattern = "grain"
    elif "stone" in low or "limestone" in low or "granite" in low:
        base = (0.52, 0.51, 0.48) if "river" not in low else (0.68, 0.58, 0.44)
        pattern = "brick"
    elif "sandstone" in low or "clay" in low:
        base = (0.78, 0.54, 0.34)
        pattern = "brick"
    elif "wall" in low or "lime" in low:
        if "river" in low:
            base = (0.82, 0.64, 0.45)
        elif "highland" in low:
            base = (0.60, 0.61, 0.63)
        else:
            base = (0.88, 0.81, 0.68)
        pattern = "plaster"
    elif "iron" in low:
        base = (0.28, 0.29, 0.32)
        pattern = "plaster"
    elif "trim" in low or "brass" in low or "gold" in low:
        base = (0.78, 0.56, 0.22)
        pattern = "grain"
    elif "cloth" in low:
        if "highland" in low:
            base = (0.36, 0.30, 0.56)
        elif "river" in low:
            base = (0.18, 0.56, 0.60)
        else:
            base = (0.30, 0.52, 0.26)
        pattern = "weave"
    else:
        base = (0.68, 0.62, 0.52)
        pattern = "plaster"

    if "light" in low or "0 " in low or "1 " in low:
        base = tuple(min(0.96, c * 1.12) for c in base)
    elif "dark" in low or "3 " in low:
        base = tuple(c * 0.80 for c in base)
    return base, pattern


def synth_texture(rel_path: str, size: int = 64) -> np.ndarray:
    base, pat = palette_for_name(rel_path)
    seed = int(hashlib.md5(rel_path.encode()).hexdigest()[:8], 16)
    rng = np.random.default_rng(seed)
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    noise = rng.normal(0.0, 0.035, (size, size)).astype(np.float32)

    if pat == "tile":
        rows, cols = 6, 4
        ry = y * rows
        rx = x * cols + (np.floor(ry) % 2) * 0.5
        fy, fx = ry - np.floor(ry), rx - np.floor(rx)
        seam = np.clip(np.minimum(np.minimum(fx, 1 - fx) * 10, fy * 8), 0.55, 1.0)
        mod = seam * (0.90 + 0.14 * (1 - fy)) + noise
    elif pat == "brick":
        rows, cols = 6, 3
        ry = y * rows
        rx = x * cols + (np.floor(ry) % 2) * 0.5
        fy, fx = ry - np.floor(ry), rx - np.floor(rx)
        seam = np.clip(np.minimum(np.minimum(fx, 1 - fx) * 12, np.minimum(fy, 1 - fy) * 10), 0.65, 1.0)
        mod = seam + noise
    elif pat == "grain":
        wave = 0.08 * np.sin((x * 16.0 + np.sin(y * 6.283) * 0.4) * 6.283)
        mod = 0.96 + wave + noise
    elif pat == "weave":
        w = 0.05 * (np.sin(x * 32 * 3.14159) + np.sin(y * 32 * 3.14159))
        mod = 0.98 + w + noise
    else:
        mod = 0.98 + 0.04 * np.sin(x * 6.283) * np.cos(y * 6.283) + noise

    img = np.stack([np.clip(base[c] * mod, 0.0, 1.0) for c in range(3)], axis=-1)
    return (img * 255.0).astype(np.uint8)


def main():
    showcase_map = {
        "previews/M8-Gebaeude-FINAL-alpine.png": os.path.join(PREV_SRC, "stage-A", "lineup_alpine.png"),
        "previews/M8-Gebaeude-FINAL-highland.png": os.path.join(PREV_SRC, "stage-A", "lineup_highland.png"),
        "previews/M8-Gebaeude-FINAL-river.png": os.path.join(PREV_SRC, "stage-A", "lineup_river.png"),
        "previews/M8-Alpenbund-Weltmodell.png": os.path.join(PREV_SRC, "stage-A", "godot_ingame_hq.png"),
        "previews/M8-Natur-Sonne.png": os.path.join(PREV_SRC, "godot_ingame_nah.png"),
        "previews/M8-Natur-Regen.png": os.path.join(PREV_SRC, "mittel.png"),
        "previews/M8-Gebaeude-FINAL-Detailvergleich.png": os.path.join(PREV_SRC, "preview_village_diorama.png"),
        "previews/M8-Berufsfiguren-Modellrender.png": os.path.join(PREV_SRC, "preview_carrier.png"),
        "M8-Berufsfiguren-Modellrender.png": os.path.join(PREV_SRC, "preview_carrier.png"),
        "M7-Holzfaeller-Modellrender.png": os.path.join(PREV_SRC, "preview_woodcutter_hut.png"),
        "M6-KI-Testkarte.png": os.path.join(PREV_SRC, "stage-A", "godot_ingame_hq.png"),
    }

    created_grain = 0
    created_showcase = 0
    for root, _, files in os.walk(PROJ_DIR):
        if ".godot" in root.split(os.sep):
            continue
        for fn in files:
            if not fn.endswith(".png.import"):
                continue
            src = os.path.join(root, fn[:-7])
            if os.path.exists(src):
                continue
            rel = os.path.relpath(src, PROJ_DIR)
            if rel in showcase_map and os.path.exists(showcase_map[rel]):
                os.makedirs(os.path.dirname(src), exist_ok=True)
                shutil.copyfile(showcase_map[rel], src)
                created_showcase += 1
            else:
                write_png_rgb(src, synth_texture(rel, 64))
                created_grain += 1

    print(f"STAGE_C_IMAGES_DONE grain={created_grain} showcase={created_showcase} total={created_grain + created_showcase}")


if __name__ == "__main__":
    main()
