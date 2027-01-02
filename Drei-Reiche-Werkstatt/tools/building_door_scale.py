#!/usr/bin/env python3
"""Adjust building entrances to human scale while preserving shared materials.

One Godot world unit represents 6.5 metres. The game fits each building uniformly
into 90% x 88% of its footprint. This post-processing step changes vertex data
in place, retaining geometry counts, node names, UVs and shared materials.

Usage: python3 tools/building_door_scale.py [--verify]
"""
import hashlib, json, os, re, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shared_building_textures as shared

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
METRES = 6.5
VERSION = 1


def local_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    r = np.array([
        [1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
        [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
    m = np.eye(4)
    m[:3, :3] = r * np.array(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


class Model:
    def __init__(self, path, entry):
        self.path = path
        self.entry = entry
        self.doc, binary = shared.read_glb(path)
        self.bin = bytearray(binary)
        self.nodes = self.doc["nodes"]
        self.world = {}
        self.parent = {}
        self.meshes = {}

        def walk(i, p):
            self.world[i] = p @ local_matrix(self.nodes[i])
            for c in self.nodes[i].get("children", []):
                self.parent[c] = i
                walk(c, self.world[i])

        for i in self.doc["scenes"][self.doc.get("scene", 0)]["nodes"]:
            walk(i, np.eye(4))
        for i in self.world:
            n = self.nodes[i]
            if "mesh" not in n:
                continue
            parts = []
            m = self.world[i]
            for pr in self.doc["meshes"][n["mesh"]]["primitives"]:
                pi = pr["attributes"]["POSITION"]
                ni = pr["attributes"].get("NORMAL")
                local = self.view(pi).astype(float)
                pts = local @ m[:3, :3].T + m[:3, 3]
                normals = None
                if ni is not None:
                    normals = self.view(ni).astype(float) @ np.linalg.inv(m[:3, :3])
                    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)
                parts.append({"pi": pi, "ni": ni, "pts": pts, "normals": normals})
            self.meshes[i] = parts
        self.lo, self.hi = self.bounds()
        self.fit = min(
            self.entry["size"][0] * .90 / max(self.hi[0]-self.lo[0], .1),
            self.entry["size"][1] * .88 / max(self.hi[2]-self.lo[2], .1))
        self.unit = 1.0 / (self.fit * METRES)  # model units per real metre

    def view(self, i):
        a = self.doc["accessors"][i]
        v = self.doc["bufferViews"][a["bufferView"]]
        if a["componentType"] != 5126 or a["type"] != "VEC3":
            raise ValueError("Unsupported vertex format: " + self.path)
        stride = v.get("byteStride", 12)
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], 3), dtype="<f4", buffer=self.bin,
                          offset=off, strides=(stride, 4))

    def points(self, i):
        return np.concatenate([p["pts"] for p in self.meshes[i]])

    def box(self, ids):
        p = np.concatenate([self.points(i) for i in ids])
        return p.min(0), p.max(0)

    def bounds(self):
        return self.box(list(self.meshes))

    def descendants(self, i):
        out = []
        if i in self.meshes:
            out.append(i)
        for c in self.nodes[i].get("children", []):
            out.extend(self.descendants(c))
        return out

    def ancestors(self, i):
        out = [i]
        while i in self.parent:
            i = self.parent[i]
            out.append(i)
        return out

    def name(self, i):
        return self.nodes[i].get("name", "")


def base_name(n):
    return re.sub(r"\.\d{3}$", "", n)


def find_named(model, name):
    return next((i for i in model.meshes if model.name(i) == name), None)


def measure(model):
    k = model.fit * METRES
    result = []
    for i in model.meshes:
        if model.name(i).endswith("_Leaf") and "Door" in model.name(i):
            a, b = model.box([i])
            result.append({
                "node": model.name(i),
                "height_m": round(float((b[1]-a[1])*k), 3),
                "threshold_m": round(float((a[1]-model.lo[1])*k), 3),
                "width_m": round(float(max(b[0]-a[0], b[2]-a[2])*k), 3)})
    tunnel = find_named(model, "TunnelVoid")
    if tunnel is not None:
        a, b = model.box([tunnel])
        result.append({
            "node": "TunnelVoid",
            "height_m": round(float((b[1]-a[1])*k), 3),
            "threshold_m": round(float((a[1]-model.lo[1])*k), 3),
            "width_m": round(float(max(b[0]-a[0], b[2]-a[2])*k), 3)})
    return result


def normalize_vec(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-12)


def adjust(path, entry, force=False):
    model = Model(path, entry)
    doc = model.doc
    if doc.get("asset", {}).get("extras", {}).get("human_scale_doors") and not force:
        return measure(model)
    u = model.unit
    ground = model.lo[1]

    def metres(y):
        return (y-ground)/u

    leaves = [i for i in model.meshes if model.name(i).endswith("_Leaf") and "Door" in model.name(i)]
    tunnel = find_named(model, "TunnelVoid")
    if not leaves and tunnel is None:
        return []

    # Work in metric coordinates relative to the building's ground level.
    origin = np.array([0., ground, 0.])
    for parts in model.meshes.values():
        for p in parts:
            p["pts"] = (p["pts"]-origin)/u
            p["out"] = p["pts"].copy()
            p["nout"] = None if p["normals"] is None else p["normals"].copy()

    def box(ids):
        return model.box(ids)

    handled = set()

    def assign(ids, fn):
        for i in ids:
            for p in model.meshes[i]:
                pts, ns = fn(p["pts"].copy(), None if p["normals"] is None else p["normals"].copy())
                p["out"] = pts
                p["nout"] = ns
            handled.add(i)

    vertical_anchors = []

    if leaves:
        leaf = leaves[0]
        door = model.parent[leaf]
        door_ids = model.descendants(door)
        la, lb = box([leaf])
        old_base = float(la[1])
        old_height = float(lb[1]-la[1])
        target = 2.18 if entry["role"] == "hq" else 2.10
        new_base = min(old_base, .45 if entry["role"] in ("port", "shipyard") else .30)
        has_canopy = any("_Hood" in model.name(i) for i in door_ids)
        clearance = 2.48 if has_canopy else 2.38
        required_top = new_base + clearance

        walls = []
        for i in model.meshes:
            nm = base_name(model.name(i))
            if nm in ("WallBody", "WallLower", "WallUpper", "Mill_Tower", "Tower_Shaft"):
                walls.append(i)

        door_center = (la+lb)*.5

        def wall_score(i):
            a, b = box([i])
            # Match the wall directly behind this entrance.
            dx = max(a[0]-door_center[0], 0, door_center[0]-b[0])
            dz = min(abs(a[2]-door_center[2]), abs(b[2]-door_center[2]))
            return abs(a[1]-old_base)*2 + dx*3 + dz

        lower_candidates = [i for i in walls if base_name(model.name(i)) != "WallUpper"]
        main = min(lower_candidates, key=wall_score) if lower_candidates else None
        old_top = float(box([main])[1][1]) if main is not None else old_base+old_height*1.15
        upper = None
        if main is not None and base_name(model.name(main)) == "WallLower":
            ma, mb = box([main])
            candidates = [i for i in walls if base_name(model.name(i)) == "WallUpper"]
            if candidates:
                upper = min(candidates, key=lambda i: abs(float((box([i])[0][1])-mb[1])) +
                            abs(float((box([i])[0][0]+box([i])[1][0]-ma[0]-mb[0])*.5)))

        old_wall = max(old_top-old_base, .1)
        role = entry["role"]
        if upper is not None:
            full_old_top = float(box([upper])[1][1])
            first_top = max(required_top, new_base+old_wall)
            upper_height = full_old_top-old_top
            new_upper_height = max(2.15, upper_height)
            full_new_top = first_top+new_upper_height
            anchors = [(0., 0.), (old_base, new_base), (old_top, first_top),
                       (full_old_top, full_new_top)]
            wall_top = full_new_top
            old_wall_top = full_old_top
        elif role == "mill" or main is not None and base_name(model.name(main)) == "Tower_Shaft":
            # Keep towers tall enough for the enlarged entrance and its canopy.
            new_wall = max(old_wall, clearance+.35)
            if role == "mill":
                new_wall = max(old_wall, 4.6)
            anchors = [(0., 0.), (old_base, new_base), (old_top, new_base+new_wall)]
            wall_top = new_base+new_wall
            old_wall_top = old_top
        else:
            # Large barns retain somewhat taller halls, but not oversized doors.
            new_wall = max(clearance, old_wall if old_wall <= 3.2 else 3.2+(old_wall-3.2)*.35)
            anchors = [(0., 0.), (old_base, new_base), (old_top, new_base+new_wall)]
            wall_top = new_base+new_wall
            old_wall_top = old_top

        # Remove degenerate anchor pairs.
        clean = [anchors[0]]
        for a in anchors[1:]:
            if a[0] > clean[-1][0]+1e-5 and a[1] > clean[-1][1]+1e-5:
                clean.append(a)
        anchors = clean
        vertical_anchors = anchors
        xs = np.array([a[0] for a in anchors])
        ys = np.array([a[1] for a in anchors])

        def warp(y):
            y = np.asarray(y, dtype=float)
            out = np.interp(y, xs, ys)
            out = np.where(y > xs[-1], ys[-1]+(y-xs[-1]), out)
            out = np.where(y < xs[0], ys[0]+(y-xs[0]), out)
            return out

        def derivative(y):
            d = np.ones_like(y, dtype=float)
            for j in range(len(xs)-1):
                mask = (y >= xs[j]) & (y < xs[j+1])
                d[mask] = (ys[j+1]-ys[j])/(xs[j+1]-xs[j])
            return d

        def warp_fn(p, n):
            y = p[:, 1].copy()
            p[:, 1] = warp(y)
            if n is not None:
                n[:, 1] /= derivative(y)
                n = normalize_vec(n)
            return p, n

        shift_top = float(warp(old_wall_top)-old_wall_top)

        def translated(delta):
            def fn(p, n):
                p[:, 1] += delta
                return p, n
            return fn

        # Doors: set the leaf to an exact human-scale height.
        dm = model.world[door]
        lateral = dm[:3, 0].copy()
        lateral[1] = 0
        lateral /= max(np.linalg.norm(lateral), 1e-12)
        origin_door = (dm[:3, 3]-origin)/u
        origin_door[1] = old_base

        old_width = float(max(lb[0]-la[0], lb[2]-la[2]))
        # Doors remain proportionate: about 1.1 m wide, slightly wider for HQ/storage.
        target_width = 1.35 if role == "hq" else (1.25 if role == "storage" else 1.10)
        width_factor = target_width/max(old_width, 1e-6)
        height_factor = target/old_height

        # Keep the original footprint so Godot's uniform fitting scale stays exact.
        orig_lo = (model.lo-origin)/u
        orig_hi = (model.hi-origin)/u

        def fits(factor):
            for i in door_ids:
                p = model.points(i)
                rel = (p-origin_door) @ lateral
                q = p + np.outer(rel*(factor-1), lateral)
                for axis in (0, 2):
                    if q[:, axis].min() < orig_lo[axis]-1e-4 or q[:, axis].max() > orig_hi[axis]+1e-4:
                        return False
            return True

        if width_factor > 1 and not fits(width_factor):
            lo_f, hi_f = 1., width_factor
            for _ in range(24):
                mid = (lo_f+hi_f)*.5
                if fits(mid):
                    lo_f = mid
                else:
                    hi_f = mid
            width_factor = lo_f

        hoods = [i for i in door_ids if "_Hood" in model.name(i)]
        canopy_old_center = float((box(hoods)[0][1]+box(hoods)[1][1])*.5) if hoods else 0.
        brackets = [i for i in door_ids if "_Brack" in model.name(i)]
        bracket_min = [0., 1.]
        if brackets:
            ba, bb = box(brackets)
            bracket_min = [float(ba[1]), .42/max(float(bb[1]-ba[1]), 1e-6)]

        # Each door component is transformed independently.
        def set_door(wf):
            for i in door_ids:
                nm = model.name(i)
                kind = "step" if "_Step" in nm else ("canopy" if "_Hood" in nm else
                       ("bracket" if "_Brack" in nm else "door"))
                for p in model.meshes[i]:
                    q = p["pts"].copy()
                    n = None if p["normals"] is None else p["normals"].copy()
                    rel = (q-origin_door) @ lateral
                    q += np.outer(rel*(wf-1), lateral)
                    vertical = 1.
                    if kind == "step":
                        ratio = new_base/max(old_base, 1e-6)
                        q[:, 1] = q[:, 1]*ratio
                        vertical = ratio
                    elif kind == "canopy":
                        q[:, 1] = new_base+target+.25+(q[:, 1]-canopy_old_center)*.65
                        vertical = .65
                    elif kind == "bracket":
                        q[:, 1] = new_base+target-.20+(q[:, 1]-bracket_min[0])*bracket_min[1]
                        vertical = bracket_min[1]
                    else:
                        q[:, 1] = new_base+(q[:, 1]-old_base)*height_factor
                        vertical = height_factor
                    if n is not None:
                        nl = n @ lateral
                        n += np.outer(nl*(1/wf-1), lateral)
                        n[:, 1] /= max(vertical, 1e-6)
                        n = normalize_vec(n)
                    p["out"] = q
                    p["nout"] = n
                handled.add(i)

        set_door(width_factor)

        # Windows become consistent human-sized openings.
        window_groups = []
        for i in model.nodes_indices() if hasattr(model, "nodes_indices") else range(len(model.nodes)):
            nm = model.name(i)
            if nm.startswith(("WinF", "WinS", "WinB")) and "mesh" not in model.nodes[i]:
                window_groups.append(i)

        def set_windows():
            for wi in window_groups:
                ids = model.descendants(wi)
                if not ids:
                    continue
                a, b = box(ids)
                center = (model.world[wi][:3, 3]-origin)/u
                wm = model.world[wi]
                lat = wm[:3, 0].copy()
                lat[1] = 0
                lat /= max(np.linalg.norm(lat), 1e-12)
                frames = [i for i in ids if model.name(i).endswith("_Frame") or "_Frame." in model.name(i)]
                fa, fb = box(frames or ids)
                old_h = float(fb[1]-fa[1])
                if old_h <= 0:
                    continue
                target_h = 1.05
                f = target_h/old_h
                cy = float(warp(center[1]))
                # Keep windows inside the wall of this floor.
                lower_limit = new_base+.85
                upper_limit = wall_top-.12
                half = (b[1]-a[1])*f*.5
                if upper_limit-lower_limit > 2*half:
                    cy = min(max(cy, lower_limit+half), upper_limit-half)
                else:
                    cy = (lower_limit+upper_limit)*.5

                def make(factor, cy):
                    data = {}
                    for i in ids:
                        data[i] = []
                        for p in model.meshes[i]:
                            q = p["pts"].copy()
                            rel = (q-center) @ lat
                            q += np.outer(rel*(factor-1), lat)
                            q[:, 1] = cy+(q[:, 1]-center[1])*factor
                            data[i].append(q)
                    return data

                data = make(f, cy)
                if f > 1:
                    for _ in range(20):
                        pts = np.concatenate([q for arr in data.values() for q in arr])
                        inside = all(pts[:, ax].min() >= orig_lo[ax]-1e-4 and
                                     pts[:, ax].max() <= orig_hi[ax]+1e-4 for ax in (0, 2))
                        if inside or f <= 1.001:
                            break
                        f = 1+(f-1)*.8
                        data = make(f, cy)
                for i in ids:
                    for p, q in zip(model.meshes[i], data[i]):
                        p["out"] = q
                        if p["normals"] is not None:
                            n = p["normals"].copy()
                            nl = n @ lat
                            n += np.outer(nl*(1/f-1), lat)
                            n[:, 1] /= f
                            p["nout"] = normalize_vec(n)
                    handled.add(i)

        set_windows()

        # HQ portico must remain tall enough to stand beneath.
        portico = [i for i in model.meshes if model.name(i).startswith("Portico_")]

        for i in model.meshes:
            if i in handled:
                continue
            nm = model.name(i)
            chain = [model.name(j) for j in model.ancestors(i)]
            a, b = box([i])

            moving = next((j for j in model.ancestors(i)
                           if model.name(j) in ("MillSails", "WaterWheel", "SawWheel")), None)
            if moving is not None:
                pivot = float(metres(model.world[moving][1, 3]))
                delta = float(warp(pivot)-pivot) if model.name(moving) == "MillSails" else 0.
                assign([i], translated(delta))
                continue

            dormer = next((j for j in model.ancestors(i) if model.name(j).startswith("Dormer_")
                           and "mesh" not in model.nodes[j]), None)
            if dormer is not None:
                assign([i], translated(shift_top))
                continue

            if "_Props_" in nm or nm.startswith(("Anchor_", "Crate_", "Block_", "Millstone", "Boat_")):
                # Yard objects retain their shape. Lower them only if they stand
                # on a raised platform.
                if role in ("port", "shipyard") and "_Props_" in nm:
                    # Translate each prop as a whole using its lower edge.
                    assign([i], translated(float(warp(max(0., a[1]))-a[1])))
                else:
                    assign([i], translated(0.))
                continue

            if nm.startswith("Roof") or nm.startswith("GableWall"):
                assign([i], translated(shift_top))
                continue

            assign([i], warp_fn)

        if portico:
            # Ensure the portico beam is above a person's head and above the door.
            beams = [i for i in portico if model.name(i).startswith("Portico_Beam")]
            if beams:
                beam = beams[0]
                current = np.concatenate([p["out"] for p in model.meshes[beam]])
                beam_bottom = float(current[:, 1].min())
                needed = new_base+target+.22
                if beam_bottom < needed:
                    delta = needed-beam_bottom
                    for i in portico:
                        nm = model.name(i)
                        for p in model.meshes[i]:
                            q = p["out"]
                            if nm.startswith(("Portico_Deck", "Portico_Step", "Portico_Base")):
                                continue
                            t = np.clip((q[:, 1]-new_base)/max(beam_bottom-new_base, .01), 0, 1)
                            q[:, 1] += delta*t

        # Lowering the storage entrance must not leave its crates blocking it.
        # Move the whole stack beside the doorway and reduce oversized crates.
        if role == "storage":
            crates = [i for i in model.meshes if model.name(i).startswith("Crate_")]
            if crates:
                pts = np.concatenate([q["out"] for i in crates for q in model.meshes[i]])
                ca, cb = pts.min(0), pts.max(0)
                door_pts = np.concatenate([q["out"] for q in model.meshes[leaf]])
                da, db = door_pts.min(0), door_pts.max(0)
                overlap = min(cb[0], db[0]) - max(ca[0], da[0])
                if overlap > 0 and ca[2] < db[2] and cb[2] > da[2]-2.:
                    factor = min(1., 1.35/max(float(cb[1]-ca[1]), 1e-6))
                    base = np.array([(ca[0]+cb[0])*.5, ca[1], cb[2]])
                    width = float(cb[0]-ca[0])*factor
                    target_x = float(da[0])-.25-width*.5
                    wall_left = float(box([main])[0][0]) if main is not None else float(orig_lo[0])
                    if target_x-width*.5 >= wall_left-.1:
                        target = np.array([target_x, ca[1], cb[2]])
                        for i in crates:
                            for q in model.meshes[i]:
                                q["out"] = target+(q["out"]-base)*factor

        # Preserve original outer footprint if narrowing doors or windows reduced it.
        def current_bounds():
            pts = np.concatenate([p["out"] for parts in model.meshes.values() for p in parts])
            return pts.min(0), pts.max(0)

        ca, cb = current_bounds()
        changed_footprint = any(ca[ax] > orig_lo[ax]+.002 or cb[ax] < orig_hi[ax]-.002 for ax in (0, 2))
        if changed_footprint:
            # Find which original object defined each lost outer boundary.
            # Restore that object only where necessary by blending toward its
            # original horizontal position.
            for ax in (0, 2):
                for side in (0, 1):
                    ca, cb = current_bounds()
                    lost = (ca[ax] > orig_lo[ax]+.002) if side == 0 else (cb[ax] < orig_hi[ax]-.002)
                    if not lost:
                        continue
                    extreme = orig_lo[ax] if side == 0 else orig_hi[ax]
                    best = None
                    for i, parts in model.meshes.items():
                        for p in parts:
                            idx = int(np.argmin(p["pts"][:, ax]) if side == 0 else np.argmax(p["pts"][:, ax]))
                            dist = abs(float(p["pts"][idx, ax])-extreme)
                            if best is None or dist < best[0]:
                                best = (dist, p, idx)
                    p = best[1]
                    idx = best[2]
                    delta = extreme-float(p["out"][idx, ax])
                    # Spread a small correction over the vertices of this part.
                    vals = p["out"][:, ax]
                    span = float(vals.max()-vals.min())
                    if span > 1e-8:
                        if side == 0:
                            weight = (vals.max()-vals)/span
                        else:
                            weight = (vals-vals.min())/span
                        p["out"][:, ax] += delta*weight
                    else:
                        p["out"][:, ax] += delta

        # Translate empty moving-part pivots along with their geometry.
        for i, n in enumerate(model.nodes):
            nm = model.name(i)
            if nm == "MillSails":
                w = model.world[i][:3, 3].copy()
                y = float(metres(w[1]))
                w[1] += float(warp(y)-y)*u
                parent = model.parent.get(i)
                local = np.linalg.inv(model.world[parent]) @ np.append(w, 1) if parent is not None else np.append(w, 1)
                n["translation"] = [float(v) for v in local[:3]]

    else:
        # Mine entrances are open timber portals rather than hinged doors.
        a, b = box([tunnel])
        old_base = float(a[1])
        old_h = float(b[1]-a[1])
        target = 2.10
        factor = target/old_h
        top = old_base+old_h

        def mine_y(y):
            y = np.asarray(y, float)
            lower = old_base+(y-old_base)*factor
            return np.where(y <= old_base, y,
                            np.where(y <= top, lower, old_base+target+(y-top)*max(1., factor*.85)))

        for i, parts in model.meshes.items():
            nm = model.name(i)
            if "_Props_" in nm or nm.startswith(("Anchor_", "Cart", "Wheel", "Ore", "Rail", "Sleeper")):
                continue
            for p in parts:
                y = p["pts"][:, 1]
                p["out"][:, 1] = mine_y(y)
                if p["normals"] is not None:
                    n = p["normals"].copy()
                    d = np.where(y <= old_base, 1., np.where(y <= top, factor, max(1., factor*.85)))
                    n[:, 1] /= d
                    p["nout"] = normalize_vec(n)

    # Recompute world transforms after moving pivots, so child geometry is
    # stored relative to the new pivot and is not translated twice.
    updated_world = {}

    def update_world(i, parent_matrix):
        updated_world[i] = parent_matrix @ local_matrix(model.nodes[i])
        for c in model.nodes[i].get("children", []):
            update_world(c, updated_world[i])

    for i in doc["scenes"][doc.get("scene", 0)]["nodes"]:
        update_world(i, np.eye(4))

    # Store transformed vertices. Keep the building centered and grounded.
    all_pts = np.concatenate([p["out"] for parts in model.meshes.values() for p in parts])
    na, nb = all_pts.min(0), all_pts.max(0)
    world_lo = na*u+origin
    world_hi = nb*u+origin
    correction = np.zeros(3)
    correction[0] = -(world_lo[0]+world_hi[0])*.5
    correction[2] = -(world_lo[2]+world_hi[2])*.5
    correction[1] = -world_lo[1]

    for i, parts in model.meshes.items():
        inv = np.linalg.inv(updated_world[i])
        for p in parts:
            world = p["out"]*u+origin
            local = world @ inv[:3, :3].T + inv[:3, 3]
            view = model.view(p["pi"])
            view[:] = local.astype("<f4")
            acc = doc["accessors"][p["pi"]]
            acc["min"] = [float(v) for v in view.min(0)]
            acc["max"] = [float(v) for v in view.max(0)]
            if p["ni"] is not None:
                # Normals: world -> local uses transpose of local-to-world.
                local_n = p["nout"] @ updated_world[i][:3, :3]
                model.view(p["ni"])[:] = normalize_vec(local_n).astype("<f4")

    root_i = doc["scenes"][doc.get("scene", 0)]["nodes"][0]
    if np.max(np.abs(correction)) > 1e-7:
        root = model.nodes[root_i]
        t = np.array(root.get("translation", [0, 0, 0]), float)
        root["translation"] = [float(v) for v in (t+correction)]

    doc.setdefault("asset", {}).setdefault("extras", {})["human_scale_doors"] = VERSION
    shared.write_glb(path, doc, bytes(model.bin))
    updated = Model(path, entry)
    return measure(updated)


def update_entry(path, entry):
    model = Model(path, entry)
    lo, hi = model.lo, model.hi
    original = entry.get("bounds_blender")
    # Blender coordinates: x, y=-Godot z, z=Godot y.
    entry["bounds_blender"] = [
        [float(lo[0]), float(hi[0])],
        [float(-hi[2]), float(-lo[2])],
        [float(lo[1]), float(hi[1])]]
    # Keep the dimensions used by the generator and by entrance markers.
    # Actual regenerated dimensions are stored separately.
    entry["actual_size"] = [float(hi[0]-lo[0]), float(hi[1]-lo[1]), float(hi[2]-lo[2])]
    entry["actual_size_m"] = [round(float(v*model.fit*METRES), 3) for v in (hi[0]-lo[0], hi[1]-lo[1], hi[2]-lo[2])]
    doors = measure(model)
    if doors:
        entry["doors"] = doors
    with open(path, "rb") as f:
        entry["sha256"] = hashlib.sha256(f.read()).hexdigest()


def main():
    manifest_path = os.path.join(ROOT, "building_manifest.json")
    with open(manifest_path, encoding="utf-8") as f:
        manifest = json.load(f)
    verify_only = "--verify" in sys.argv
    errors = []
    count = 0
    for entry in manifest:
        path = os.path.join(ROOT, entry["path"])
        if verify_only:
            doors = measure(Model(path, entry))
        else:
            doors = adjust(path, entry)
            update_entry(path, entry)
            count += bool(doors)
        for d in doors:
            if not 2.0 <= d["height_m"] <= 2.2:
                errors.append(f'{entry["id"]} {d["node"]}: {d["height_m"]:.3f} m')
    if not verify_only:
        with open(manifest_path, "w", encoding="utf-8") as f:
            f.write(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
        for e in manifest:
            legacy = os.path.join(ROOT, "assets", e["culture"], e["role"] + ".glb")
            if os.path.exists(legacy):
                for d in adjust(legacy, e):
                    if not 2.0 <= d["height_m"] <= 2.2:
                        errors.append(f'{legacy} {d["node"]}: {d["height_m"]:.3f} m')
    for e in errors:
        print("FEHLER:", e)
    print(f"DOOR_SCALE buildings={len(manifest)} updated={count} errors={len(errors)}")
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
