#!/usr/bin/env python3
"""Replace duplicated images inside building GLBs with committed shared PBR textures.

Usage: python3 tools/shared_building_textures.py [--source-1k DIR]
Safe to run repeatedly. No Blender dependency.
"""
import argparse, glob, hashlib, io, json, os, struct

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SHARED = "assets_m8/shared"

def read_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, _ = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise ValueError("Not a glTF 2 binary: " + path)
    pos = 12
    doc, binary = None, b""
    while pos < len(data):
        size, kind = struct.unpack_from("<I4s", data, pos)
        chunk = data[pos + 8:pos + 8 + size]
        if kind == b"JSON":
            doc = json.loads(chunk)
        elif kind == b"BIN\x00":
            binary = chunk
        pos += 8 + size
    return doc, binary

def write_glb(path, doc, binary):
    js = json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    js += b" " * (-len(js) % 4)
    binary += b"\0" * (-len(binary) % 4)
    total = 12 + 8 + len(js) + 8 + len(binary)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(binary), b"BIN\x00") + binary)

def import_config(root, name):
    path = os.path.join(root, SHARED, name + ".import")
    if os.path.exists(path):
        return
    normal = "_nor." in name or "_normal." in name
    rough = "_rough." in name
    minor = name.startswith(("iron_metal", "hay_thatch", "ground_meadow"))
    limit = 256 if minor else 0
    params = {
        "compress/mode": 2,
        "compress/high_quality": "true" if not rough and not minor else "false",
        "compress/lossy_quality": 0.8,
        "compress/uastc_level": 0,
        "compress/rdo_quality_loss": 0.0,
        "compress/hdr_compression": 1,
        "compress/normal_map": 1 if normal else 0,
        "compress/channel_pack": 0,
        "mipmaps/generate": "true",
        "mipmaps/limit": -1,
        "mipmaps/preserve_alpha_test_coverage": "false",
        "mipmaps/alpha_test_threshold": 0.5,
        "roughness/mode": 0,
        "roughness/src_normal": '""',
        "process/fix_alpha_border": "true",
        "process/premult_alpha": "false",
        "process/normal_map_invert_y": "false",
        "process/hdr_as_srgb": "false",
        "process/hdr_clamp_exposure": "false",
        "process/size_limit": limit,
        "detect_3d/compress_to": 0,
    }
    with open(path, "w", encoding="utf-8") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n')
        for k, v in params.items():
            f.write(f"{k}={v}\n")

def convert(path, root=ROOT, source_1k=None):
    doc, binary = read_glb(path)
    images = doc.get("images", [])
    if not any("bufferView" in im for im in images):
        return False
    shared = os.path.join(root, SHARED)
    os.makedirs(shared, exist_ok=True)
    removed = set()
    for im in images:
        if "bufferView" not in im:
            continue
        vi = im["bufferView"]
        bv = doc["bufferViews"][vi]
        raw = binary[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        ext = ".png" if im.get("mimeType") == "image/png" else ".jpg"
        name = im.get("name") or hashlib.sha256(raw).hexdigest()[:16]
        name = "".join(c if c.isalnum() or c in "_-" else "_" for c in name)
        filename = name + ext
        dest = os.path.join(shared, filename)
        if not os.path.exists(dest):
            out = raw
            if source_1k and name.endswith(("_diff", "_nor")):
                src = os.path.join(source_1k, name + ".jpg")
                if os.path.exists(src) and ext == ".jpg":
                    from PIL import Image
                    image = Image.open(src).convert("RGB")
                    minor = name.startswith(("iron_metal", "hay_thatch", "ground_meadow"))
                    size = 256 if minor else 1024
                    image = image.resize((size, size), Image.Resampling.LANCZOS)
                    buf = io.BytesIO()
                    image.save(buf, "JPEG", quality=93)
                    out = buf.getvalue()
            with open(dest, "wb") as f:
                f.write(out)
        import_config(root, filename)
        im.pop("bufferView")
        im.pop("mimeType", None)
        im["uri"] = os.path.relpath(dest, os.path.dirname(os.path.abspath(path))).replace(os.sep, "/")
        removed.add(vi)

    used_other = set()
    for a in doc.get("accessors", []):
        if "bufferView" in a:
            used_other.add(a["bufferView"])
        if "sparse" in a:
            used_other.add(a["sparse"]["indices"]["bufferView"])
            used_other.add(a["sparse"]["values"]["bufferView"])
    for m in doc.get("meshes", []):
        for p in m.get("primitives", []):
            for ext in p.get("extensions", {}).values():
                if isinstance(ext, dict) and "bufferView" in ext:
                    used_other.add(ext["bufferView"])
    removed -= used_other
    mapping = {}
    new_views = []
    outbin = bytearray()
    for i, bv in enumerate(doc["bufferViews"]):
        if i in removed:
            continue
        while len(outbin) % 4:
            outbin.append(0)
        start = bv.get("byteOffset", 0)
        chunk = binary[start:start + bv["byteLength"]]
        nb = dict(bv)
        nb["byteOffset"] = len(outbin)
        outbin.extend(chunk)
        mapping[i] = len(new_views)
        new_views.append(nb)

    def remap(obj):
        if isinstance(obj, dict):
            for k, v in obj.items():
                if k == "bufferView" and isinstance(v, int):
                    obj[k] = mapping[v]
                else:
                    remap(v)
        elif isinstance(obj, list):
            for v in obj:
                remap(v)

    doc["bufferViews"] = new_views
    remap(doc)
    doc["buffers"][0]["byteLength"] = len(outbin)
    write_glb(path, doc, bytes(outbin))
    return True

import re, copy



def normalize(doc,m):
 m=copy.deepcopy(m)
 def walk(o):
  if isinstance(o,dict):
   if "index" in o and isinstance(o["index"],int):
    t=doc["textures"][o.pop("index")]
    im=doc["images"][t["source"]]
    o["file"]=os.path.basename(im.get("uri",im.get("name","")))
   for v in o.values():walk(v)
  elif isinstance(o,list):
   for v in o:walk(v)
 walk(m)
 return m

def strip(doc,defs):
 for i,m in enumerate(doc.get("materials",[])):
  name=m.get("name","")
  if not name.startswith("PR_"):continue
  if any(k in json.dumps(m) for k in ['"baseColorTexture"','"normalTexture"','"metallicRoughnessTexture"']):
   nm=normalize(doc,m)
   if name in defs and defs[name]!=nm:
    raise ValueError("Materialdefinition unterscheidet sich: "+name)
   defs[name]=nm
  elif name not in defs:
   defs[name]=copy.deepcopy(m)
  def remove(o):
   if isinstance(o,dict):
    for k in list(o):
     if k.endswith("Texture"):del o[k]
     else:remove(o[k])
  remove(m)
 for k in ("images","textures","samplers"):
  doc.pop(k,None)
 for k in ("extensionsUsed","extensionsRequired"):
  if k in doc:
   doc[k]=[e for e in doc[k] if e!="KHR_texture_transform"]
   if not doc[k]:doc.pop(k)
 return doc

def finalize(path, root=ROOT):
    doc,binary=read_glb(path)
    mp=os.path.join(root,SHARED,"materials.json")
    defs=json.load(open(mp,encoding="utf-8")) if os.path.exists(mp) else {}
    # Direct external URI imports copy images into each scene and fail with
    # VRAM-compressed textures. Store one material definition set instead.
    pending=any(k in doc for k in ("images","textures")) or any(
        m.get("name","") not in defs for m in doc.get("materials",[]) if m.get("name","").startswith("PR_"))
    if pending:
        if any("bufferView" in im for im in doc.get("images",[])):
            raise ValueError("Embedded images remain: "+path)
        strip(doc,defs)
        write_glb(path,doc,binary)
        with open(mp,"w",encoding="utf-8") as f:
            json.dump(defs,f,indent=2,sort_keys=True)
            f.write(chr(10))
    imp=path+".import"
    if os.path.exists(imp):
        text=open(imp,encoding="utf-8").read()
        updated,n=re.subn(r'^import_script/path=.*$','import_script/path="res://tools/shared_building_import.gd"',text,flags=re.M)
        if n!=1:raise ValueError("Missing import_script setting: "+imp)
        if updated!=text:
            with open(imp,"w",encoding="utf-8") as f:f.write(updated)
    return pending

def building_files(root=ROOT):
    result = []
    for base in ("assets_m8", "assets"):
        for culture in ("alpine", "highland", "river"):
            result += sorted(glob.glob(os.path.join(root, base, culture, "*.glb")))
    return result

def verify(root=ROOT):
    errors=[]
    files=building_files(root)
    mp=os.path.join(root,SHARED,"materials.json")
    if not os.path.isfile(mp):
        return files,["Gemeinsame Materialdefinition fehlt: "+SHARED+"/materials.json"]
    with open(mp,encoding="utf-8") as f:defs=json.load(f)
    textures=set()
    def walk(o):
        if isinstance(o,dict):
            if isinstance(o.get("file"),str):textures.add(o["file"])
            for v in o.values():walk(v)
        elif isinstance(o,list):
            for v in o:walk(v)
    walk(defs)
    for name in sorted(textures):
        target=os.path.join(root,SHARED,name)
        if not os.path.isfile(target):errors.append("Textur fehlt: "+SHARED+"/"+name)
        elif not os.path.isfile(target+".import"):errors.append("Importkonfiguration fehlt: "+SHARED+"/"+name)
    if not os.path.isfile(os.path.join(root,"tools","shared_building_import.gd")):
        errors.append("Importskript fehlt: tools/shared_building_import.gd")
    for path in files:
        rel=os.path.relpath(path,root)
        doc,_=read_glb(path)
        if doc.get("images") or doc.get("textures"):
            errors.append(rel+": enthält eigene Texturen statt gemeinsamer Materialien")
        for m in doc.get("materials",[]):
            name=m.get("name","")
            if name.startswith("PR_") and name not in defs:
                errors.append(rel+": unbekanntes Material "+name)
        imp=path+".import"
        if not os.path.isfile(imp) or 'import_script/path="res://tools/shared_building_import.gd"' not in open(imp,encoding="utf-8").read():
            errors.append(rel+": Importskript für gemeinsame Materialien nicht gesetzt")
    return files,errors

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source-1k")
    ap.add_argument("--verify", action="store_true")
    args = ap.parse_args()
    if not args.verify:
        changed = 0
        for p in building_files():
            converted = convert(p, source_1k=args.source_1k)
            finalized = finalize(p)
            changed += int(converted or finalized)
        print("SHARED_TEXTURES converted=", changed)
    files, errors = verify()
    for e in errors:
        print("FEHLER:", e)
    print("SHARED_TEXTURES verified=", len(files), "errors=", len(errors))
    raise SystemExit(1 if errors else 0)

if __name__ == "__main__":
    main()
