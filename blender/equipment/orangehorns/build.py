# Orange Horns: the visual mutation Sproutling gives the player's head (Head slot).
#   blender --background --factory-startup --python blender/equipment/orangehorns/build.py -- [--quick] [--no-render]
# Two separate objects (Horn_L, Horn_R) so the game scales each one at its own mount point on the head:
# bigger sizes grow the horns, not the gap between them. Curved tapered horn (rust -> orange -> golden
# tip, spiral ridges) with two small Sproutling-style leaves. One 512 texture for both, AO baked.
# Blender: 1 unit = 1 stud, the character faces -Y, z up, the head top is z = 0 (bases sink below it).
# Outputs to assets/equipment/OrangeHorns/: .blend, .fbx, textures/, renders/, mounts.json (for the config).
import json
import math
import os
import sys

import bpy  # first: the bpy module provides bmesh/mathutils
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "lib")]
import mutantkit as mk  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
QUICK = "--quick" in ARGS
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "equipment", "OrangeHorns"))
TEX = 256 if QUICK else 512

HEAD = 1.2  # design head width (R15 default head); the game rescales to the real head
BASE_X = 0.3  # horn base offset from the head centre
HORN, LEAF = 1, 2


def hexc(h):
    h = h.lstrip("#")
    return mk.srgb_to_linear(np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]))


# Sproutling palette (blender/mutants/sproutling/build.py)
C = {"base": hexc("#E8661E"), "mid": hexc("#F78E2C"), "tip": hexc("#F9B22C"), "copper": hexc("#B4441C"),
     "vein": hexc("#A9431A"), "ridge": hexc("#C2410F"), "leafBase": hexc("#C2410F"), "leafMid": hexc("#EC6C14")}


def horn_curve(side):
    """Centre line: up from inside the head, leaning out, sweeping back, tip curling forward a little."""
    t = np.linspace(0, 1, 18)
    x = side * (BASE_X + 0.26 * np.sin(t * math.pi * 0.62) ** 1.3)
    y = 0.2 * t ** 1.5 - 0.12 * np.maximum(t - 0.7, 0) ** 1.2
    z = -0.12 + 0.82 * t + 0.04 * np.sin(t * math.pi)
    return np.stack([x, y, z], 1)


def build_horn(side, idx):
    kit = mk.Kit()
    pts = horn_curve(side)
    t = np.linspace(0, 1, len(pts))
    radii = 0.115 * (1 - t) ** 1.05 + 0.014
    radii[0] *= 1.05
    kit.add_tube(pts, radii, "Horn", HORN, idx, sides=14)
    # two little leaves sprouting from the horn, facing out and back like the crown leaves
    for k, (at, yaw, length, width, lift) in enumerate(((0.5, 20, 0.42, 0.2, 40), (0.72, 140, 0.34, 0.17, 55))):
        i = int(at * (len(pts) - 1))
        o = pts[i]
        out = np.array([side * math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), 0.0])
        X = mk.unit(out * math.cos(math.radians(lift)) + np.array([0, 0, math.sin(math.radians(lift))]))
        Y = mk.unit(np.cross((0, 0, 1), X))
        Z = mk.unit(np.cross(X, Y))
        start = o + X * radii[i] * 0.6
        kit.add_leaf((start, X, Y, Z), length, width, 0.035, "Horn", LEAF, idx * 10 + k, nu=10, nv=3,
                     curl=0.22, cup=0.18, shape=0.65)
    return kit


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def paint(s):
    n = len(s["x"])
    part, lu, lv, side = s["part"], s["lu"], s["lv"], s["side"]
    col = np.tile(C["mid"], (n, 1))
    h = part == HORN
    u = lu[h]
    hc = mix(mix(C["base"], C["mid"], smoothstep(0.0, 0.4, u)), C["tip"], smoothstep(0.55, 1.0, u))
    # spiral ridges like a twisting sprout, fading towards the tip
    ang = np.arctan2(s["y"][h], s["x"][h] - np.sign(s["x"][h]) * BASE_X)
    ridge = 1 - smoothstep(0.03, 0.09, np.abs(((u * 6 + ang / (2 * math.pi)) % 1) - 0.5))
    hc = mix(hc, C["ridge"], 0.35 * ridge * (1 - smoothstep(0.6, 0.95, u)))
    col[h] = hc
    lf = part == LEAF
    u, v = lu[lf], lv[lf]
    lc = mix(mix(C["leafBase"], C["leafMid"], smoothstep(0.0, 0.45, u)), C["tip"], smoothstep(0.55, 1.0, u))
    lc = mix(lc, C["tip"], 0.45 * smoothstep(0.7, 1.0, np.abs(v)) * smoothstep(0.2, 0.6, u))
    rid = np.abs(v) < 0.045 + 0.03 * (1 - u)
    sv = u - 0.5 * np.abs(v)
    veins = (np.abs(((sv * 6.5) % 1) - 0.5) > 0.44) & (np.abs(v) > 0.05) & (np.abs(v) < 0.85) & (u > 0.08) & (u < 0.9)
    lc = mix(lc, C["vein"], 0.55 * rid)
    lc = mix(lc, C["vein"], 0.4 * veins)
    under = side[lf] < 0
    lc[under] = mix(lc[under], C["copper"], 0.5) * 0.85
    col[lf] = lc
    return col


def head_proxy():
    """Grey rounded head for renders only (not exported)."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=HEAD / 2, location=(0, 0, -HEAD / 2 + 0.05))
    o = bpy.context.object
    o.scale = (1.0, 0.95, 0.92)
    bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.new("Head")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.75, 0.62, 0.5, 1)
    o.data.materials.append(mat)
    return o


def main():
    mk.reset_scene()
    objs = []
    for name, side, idx in (("Horn_L", 1, 1), ("Horn_R", -1, 2)):
        objs.append(mk.build_mesh(build_horn(side, idx), name))
    # one texture for both horns: join temporarily for UVs/paint/AO, then split again by object name
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = "OrangeHorns"
    mk.unwrap(joined, density={HORN: 1.0, LEAF: 0.8})
    pix, samples = mk.texel_samples(joined, TEX)
    rgb = np.zeros((TEX * TEX, 3), np.float32)
    filled = np.zeros(TEX * TEX, bool)
    rgb[pix] = paint(samples)
    filled[pix] = True
    rgb = mk.dilate(rgb, filled, TEX)
    ao = mk.bake_ao(joined, TEX, samples=16 if QUICK else 64, distance=0.3)
    albedo = mk.image_from_rgb("OrangeHorns_Albedo", rgb * (0.72 + 0.28 * ao)[:, None], TEX)
    mk.save_png(albedo, os.path.join(OUT, "textures", "OrangeHorns_Albedo.png"))
    joined.data.materials.append(mk.matte_material("OrangeHorns", albedo))
    # split back into the two horns (loose parts -> by side of x)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    xs = np.zeros(len(joined.data.vertices) * 3, np.float32)
    joined.data.vertices.foreach_get("co", xs)
    sel = xs.reshape(-1, 3)[:, 0] < 0
    joined.data.vertices.foreach_set("select", sel)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    left = joined
    right = [o for o in bpy.context.scene.objects if o.type == "MESH" and o is not left][0]
    left.name, right.name = "Horn_L", "Horn_R"
    for o in (left, right):
        o.data.name = o.name

    # Mount data for the game (Roblox space: x = -Blender x, y = Blender z, z = Blender y), relative to the
    # bottom centre of each part's bounding box: where the base centre sits, in design studs.
    mounts = {}
    tris = 0
    for o in (left, right):
        V = np.array([v.co for v in o.data.vertices])
        lo, hi = V.min(0), V.max(0)
        bottom_centre = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]])
        side = 1 if o is left else -1
        base = np.array([side * BASE_X, 0.0, -0.12])
        d = base - bottom_centre
        mounts[o.name] = {"BaseOffset": [round(float(-d[0]), 4), round(float(d[2]), 4), round(float(d[1]), 4)],
                          "Size": [round(float(hi[0] - lo[0]), 4), round(float(hi[2] - lo[2]), 4), round(float(hi[1] - lo[1]), 4)],
                          "MountX": round(-side * BASE_X / HEAD, 4)}
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    info = {"HeadWidth": HEAD, "Sink": 0.12, "Parts": mounts, "triangles": tris, "texture": TEX}
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "mounts.json"), "w") as f:
        json.dump(info, f, indent=2)
    print("[OrangeHorns]", info)
    mk.export_fbx(os.path.join(OUT, "OrangeHorns.fbx"), [left, right])

    if "--no-render" not in ARGS:
        head_proxy()
        mk.studio(target_z=0.2, radius=0.9)
        bpy.data.objects["Plane"].location.z = -HEAD - 0.05  # the shadow-catcher floor under the head
        bpy.context.scene.cycles.samples = 24 if QUICK else 96
        mk.render_views({"front": (0, 8), "three_quarter": (-38, 18), "side": (-90, 8), "back": (180, 14)},
                        (0, 0, 0.25), 3.6, os.path.join(OUT, "renders"), "OrangeHorns", res=480 if QUICK else 900)
        head = bpy.data.objects["Sphere"]
        bpy.data.objects.remove(head)
    albedo.pack()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "OrangeHorns.blend"), relative_remap=True)
    print("[OrangeHorns] done ->", OUT)


main()
