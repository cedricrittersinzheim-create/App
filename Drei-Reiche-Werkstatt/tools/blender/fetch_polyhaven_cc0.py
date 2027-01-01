import os, json, urllib.request

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CACHE_DIR = "/workspace/polyhaven-cc0-cache"
OUT_DIR = os.path.join(os.path.dirname(__file__), "textures_cc0")
os.makedirs(CACHE_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

ASSETS = {
    "alpine_roof": "clay_roof_tiles_02",
    "alpine_wall": "plastered_wall",
    "alpine_timber": "weathered_brown_planks",
    "alpine_stone": "rustic_stone_wall_02",
    "highland_roof": "roof_slates_02",
    "highland_wall": "medieval_blocks_03",
    "highland_timber": "dark_wood",
    "highland_stone": "stone_wall",
    "river_roof": "ceramic_roof_01",
    "river_wall": "red_brick_03",
    "river_stone": "sandstone_blocks_05",
    "river_timber": "rough_wood",
    "rock_cliff": "mossy_rock",
    "hay_thatch": "thatch_roof_angled",
    "iron_metal": "rusty_metal_02",
    "ground_meadow": "aerial_grass_rock",
}
HEADERS = {"User-Agent": "DreiReicheWerkstatt/1.0"}

def fetch_json(url):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))

def download_file(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 1000:
        return
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=30) as r:
        data = r.read()
    with open(dest, "wb") as f:
        f.write(data)

def pick_url(files_dict, map_keys):
    for mk in map_keys:
        if mk in files_dict:
            res_dict = files_dict[mk]
            for res in ("1k", "2k"):
                if res in res_dict:
                    fmt_dict = res_dict[res]
                    for fmt in ("jpg", "png"):
                        if fmt in fmt_dict and "url" in fmt_dict[fmt]:
                            return fmt_dict[fmt]["url"], fmt
    return None, None

credits_lines = [
    "# Credits & Asset Licenses",
    "",
    "All 3D building models in Drei-Reiche-Werkstatt are original procedural architectural models generated with Blender 4.2.3 LTS (tools/blender/).",
    "",
    "## Photo-Scanned PBR Textures (CC0 1.0 Public Domain)",
    "Downloaded via the [Poly Haven](https://polyhaven.com/) API under the **CC0 1.0 Universal** license:",
    "",
]

for slot, asset_id in ASSETS.items():
    files = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    diff_url, diff_ext = pick_url(files, ["Diffuse", "col", "albedo"])
    nor_url, nor_ext = pick_url(files, ["nor_gl", "Normal"])
    rough_url, rough_ext = pick_url(files, ["Rough", "rough_ao", "arm"])
    if not diff_url:
        raise RuntimeError(f"No Diffuse found for {asset_id}: keys={list(files.keys())}")
    download_file(diff_url, os.path.join(CACHE_DIR, f"{slot}_diff.{diff_ext}"))
    if nor_url:
        download_file(nor_url, os.path.join(CACHE_DIR, f"{slot}_nor.{nor_ext}"))
    if rough_url:
        download_file(rough_url, os.path.join(CACHE_DIR, f"{slot}_rough.{rough_ext}"))
    print(f"OK {slot:16s} <- {asset_id:24s} (diff={diff_ext}, nor={nor_ext}, rough={rough_ext})")
    credits_lines.append(f"- **{asset_id}** ({slot}) — https://polyhaven.com/a/{asset_id} (CC0 1.0)")

credits_path = os.path.join(PROJ_DIR, "CREDITS.md")
with open(credits_path, "w", encoding="utf-8") as f:
    f.write("\n".join(credits_lines) + "\n")
print(f"Wrote {credits_path}")