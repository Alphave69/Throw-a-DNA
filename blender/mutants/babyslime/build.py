# Baby Slime remaster (Common, biome 1): organic Blender model built from the in-game slime.
#   blender --background --factory-startup --python blender/mutants/babyslime/build.py -- [--quick] [--no-render]
# Input: reference.json next to this file (dump_reference.luau: the game's config and every part of the
# current model at Normal size). Outputs to assets/mutants/BabySlime/.
#
# Hybrid for Roblox: Blender makes the geometry, Roblox keeps colour, transparency and glow. Every
# object below is one MeshPart named after the SlimeRig role it plays (Body, Eye, Iris, Shine, HappyArc,
# Brow, Dna, CoreGlow, Bubble), with no textures: the game sets Color/Material/Transparency per part as
# it does today, so the translucent jelly, Neon DNA and capped PointLight stay Roblox features.
# 15 parts instead of 40; the old model stays the game default until this one is approved.
import json
import math
import os
import sys

import bpy  # first: the bpy module provides bmesh/mathutils
import bmesh  # noqa: I001
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "lib")]
import mutantkit as mk  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
QUICK = "--quick" in ARGS
OLD = "--old" in ARGS  # rebuild the current in-game geometry instead, for the old/new comparison
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "mutants", "BabySlime"))
REF = json.load(open(os.path.join(HERE, "reference.json")))
for _i, _p in enumerate(REF["parts"]):
    _p["i"] = _i  # parts and every pose list share this order (the model's children)
CFG = REF["config"]
B = CFG["Body"]


def rb(v):
    """Roblox (x, y up, face -Z) -> Blender (x, y, z up, face -Y): a 180 degree turn about up, then Y/Z swap.
    The FBX export (axis_forward Z, axis_up Y) turns it back exactly."""
    return np.array([-v[0], v[2], v[1]], float)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


COL = {k: hexc(v) for k, v in CFG["Colors"].items()}

# --- body: CreatureMesh (src/shared/Creatures/CreatureMesh.luau) ported, in Roblox coordinates -------------------
ASYM = {-1: (1.0, 0.0), 1: (0.92, 3.0)}
HORN_SOFT = 1.4  # wider horn base (sigma factor) for a softer, rounder horn than the game's
EYE_SINK = 0.035  # the eyes sit this much deeper than in the game: a softer bulge, no white rim  # per horn: length factor, extra tilt (degrees): slight asymmetry


def height_share(u, flat):
    c = math.cos(u)
    if c > 0:
        c = c ** flat
    return (1 - c) / 2


def profile(u):
    s = height_share(u, B["BaseFlatten"])
    r = math.sin(u) ** B["Roundness"]
    return s, r * (1 - B["Taper"] * s ** B["TaperPower"])


def body_point(u, phi, organic=True):
    s, w = profile(u)
    bulge = 1 + B["BackBulge"] * 4 * s * (1 - s) * max(0.0, math.cos(phi - B["BulgeAngle"]))
    if organic and not OLD:  # soft lumps on the back only: the face keeps the game's exact surface
        back = max(0.0, math.sin(phi))
        bulge *= 1 + back * math.sin(u) * (0.012 * math.sin(3 * phi + 0.7) + 0.008 * math.cos(5 * phi + 2 * u))
    x = B["Width"] / 2 * w * bulge * math.cos(phi) + B["Lean"] * s * s
    z = B["Depth"] / 2 * w * bulge * math.sin(phi)
    y = -B["Sink"] + (B["Top"] + B["Sink"]) * s
    return np.array([x, y, z])


def horn_anchor(side):
    H = B["Horn"]
    u = math.acos(1 - 2 * H["At"])
    a = body_point(u, H["Phi"] if side > 0 else math.pi - H["Phi"], organic=False)
    t = math.radians(H["Tilt"] + (0 if OLD else ASYM[side][1]))
    return a, mk.unit(np.array([side * math.sin(t), math.cos(t), H["Forward"]]))


def build_body(rings, segs):
    H = B["Horn"]
    horns = [(horn_anchor(s), H["Length"] * (1 if OLD else ASYM[s][0])) for s in (-1, 1)]
    sigma = H["Radius"] * (1 if OLD else HORN_SOFT)

    def bump(p):
        for (a, d), lift in horns:
            g = math.exp(-np.sum((p - a) ** 2) / (sigma * sigma))
            p = p + lift * g * d
        return p

    V = [bump(body_point(0, 0))]
    for i in range(1, rings):
        for j in range(segs):
            V.append(bump(body_point(math.pi * i / rings, 2 * math.pi * j / segs)))
    V.append(bump(body_point(math.pi, 0)))
    top = len(V) - 1

    def ring(i, j):
        return 1 + (i - 1) * segs + (j % segs)

    F = [(0, ring(1, j), ring(1, j + 1)) for j in range(segs)]
    for i in range(1, rings - 1):
        for j in range(segs):
            F.append((ring(i, j), ring(i + 1, j), ring(i + 1, j + 1), ring(i, j + 1)))
    F += [(top, ring(rings - 1, j + 1), ring(rings - 1, j)) for j in range(segs)]
    return [rb(v) for v in V], F


# --- small mesh helpers --------------------------------------------------------------------------------
def ellipsoid(c, axes, radii, nseg=20, nring=12):
    """axes: 3 unit vectors (Blender) for the radii."""
    V, F = [c + axes[2] * radii[2]], []
    for i in range(1, nring):
        ph = math.pi * i / nring
        for j in range(nseg):
            th = 2 * math.pi * j / nseg
            V.append(c + axes[0] * radii[0] * math.sin(ph) * math.cos(th) + axes[1] * radii[1] * math.sin(ph) * math.sin(th)
                     + axes[2] * radii[2] * math.cos(ph))
    V.append(c - axes[2] * radii[2])

    def r(i, j):
        return 1 + (i - 1) * nseg + j % nseg

    F += [(0, r(1, j), r(1, j + 1)) for j in range(nseg)]
    for i in range(1, nring - 1):
        F += [(r(i, j), r(i + 1, j), r(i + 1, j + 1), r(i, j + 1)) for j in range(nseg)]
    F += [(len(V) - 1, r(nring - 1, j + 1), r(nring - 1, j)) for j in range(nseg)]
    return V, F


def tube(pts, radii, sides=12):
    """Closed tube with rounded ends (small hemispheres), parallel-transported rings."""
    pts = [np.asarray(p, float) for p in pts]
    n = len(pts)
    T = [mk.unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]) for i in range(n)]
    a = mk.unit(np.cross(T[0], [0, 0, 1]) if abs(T[0][2]) < 0.9 else np.cross(T[0], [1, 0, 0]))
    V, F, frames = [], [], []
    for i in range(n):
        if i:
            a = mk.unit(a - T[i] * np.dot(a, T[i]))
        frames.append((a, np.cross(T[i], a)))
    for i in range(n):
        a, b = frames[i]
        for k in range(sides):
            t = 2 * math.pi * k / sides
            V.append(pts[i] + radii[i] * (a * math.cos(t) + b * math.sin(t)))
    for i in range(n - 1):
        F += [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for k in range(sides)]
    for end, sign in ((0, -1), (n - 1, 1)):
        V.append(pts[end] + T[end] * sign * radii[end] * 0.9)
        c = len(V) - 1
        F += [(c, end * sides + (k + 1) % sides, end * sides + k) for k in range(sides)]
    return V, F


def merge(*meshes):
    V, F = [], []
    for v, f in meshes:
        base = len(V)
        V += [np.asarray(p, float) for p in v]
        F += [tuple(base + i for i in face) for face in f]
    return V, F


OBJECTS = []


def make(name, mesh, role, mat, side=None, ref=None):
    """ref: the game part (or first part of a merged group) whose motion this object follows."""
    V, F = mesh
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], F)
    me.validate()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)  # outward, whatever the source winding
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj["Role"] = role  # kept in the FBX as a custom property; the import guide maps names -> roles
    if side:
        obj["Side"] = side
    me.materials.append(mat)
    obj["ref"] = ref["i"] if ref else -1
    OBJECTS.append(obj)
    return obj


# --- materials (renders only: in Roblox the part's own Color/Material/Transparency apply) ------------------
def principled(name, color, rough=0.5, spec=0.3, transmission=0.0, alpha=1.0, emit=0.0, ior=1.2, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = mat.node_tree.nodes.get("Principled BSDF")
    lin = tuple(mk.srgb_to_linear(np.array(color))) + (1,)
    b.inputs["Base Color"].default_value = lin
    b.inputs["Roughness"].default_value = rough
    for key, val in (("Specular IOR Level", spec), ("Transmission Weight", transmission), ("Transmission", transmission),
                     ("IOR", ior), ("Alpha", alpha), ("Coat Weight", coat), ("Emission Strength", emit)):
        if key in b.inputs:
            b.inputs[key].default_value = val
    for key in ("Emission Color", "Emission"):
        if key in b.inputs:
            b.inputs[key].default_value = lin
            break
    return mat


def glow_material(name, color, strength, alpha):
    """Soft halo: emission mixed with transparency (Roblox: Neon part, Transparency ~0.8)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = tuple(mk.srgb_to_linear(np.array(color))) + (1,)
    em.inputs["Strength"].default_value = strength
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.inputs["Fac"].default_value = alpha
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    return mat


# --- face placement on the built body --------------------------------------------------------------------
def body_bvh(obj):
    me = obj.data
    return BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def on_surface(bvh, x, z, out=0.0):
    """Point on the face (front, -Y) at Blender (x, z), moved `out` along the normal; and the normal."""
    loc, n, _, _ = bvh.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    n = np.array(n)
    if n[1] > 0:
        n = -n
    return np.array(loc) + n * out, n


def parts(name):
    return [p for p in REF["parts"] if p["name"] == name]


def frame_of(p):
    """Part's axes in Blender: right, up, back (Roblox LookVector is the front)."""
    return [mk.unit(rb(p["r"])), mk.unit(rb(p["u"])), mk.unit(-rb(p["l"]))]


def pose_matrix(rest, pose):
    """4x4 (Roblox coords) taking a part from its rest placement to the pose: its CFrame change plus
    its size change along its own axes (SlimeRig squashes the body and blinks the eyes by size)."""
    def cf(p):
        M = np.eye(4)
        M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = p["r"], p["u"], -np.array(p["l"]), p["p"]
        return M
    S = np.diag(list(np.array(pose["s"]) / np.array(rest["s"])) + [1])
    return cf(pose) @ S @ np.linalg.inv(cf(rest))


def render_poses(out_dir, tag, res):
    """Front render of every SlimeRig pose from reference.json, applied to these objects."""
    to_r = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # Blender <-> Roblox (its own inverse)
    rest = {o.name: np.array([v.co[:] for v in o.data.vertices]) for o in OBJECTS}
    files = []
    for name in REF["poseOrder"]:
        pose = REF["poses"][name]
        for o in OBJECTS:
            i = o["ref"]
            M = pose_matrix(REF["parts"][i], pose[i])
            V = rest[o.name] @ to_r.T
            V = (np.c_[V, np.ones(len(V))] @ M.T)[:, :3] @ to_r.T
            o.data.vertices.foreach_set("co", V.astype(np.float32).ravel())
            o.data.update()
            o.hide_render = pose[i]["t"] > 0.99  # SlimeRig hides parts by transparency (arcs, shines on a blink)
        safe = name.replace(" ", "")
        files += mk.render_views({safe: (0, 6)}, (0, 0, 1.1), 2.3 * 2.3, out_dir, f"BabySlime{tag}Pose", res=res)
    for o in OBJECTS:  # back to rest before the .blend is saved
        o.data.vertices.foreach_set("co", rest[o.name].astype(np.float32).ravel())
        o.data.update()
        o.hide_render = o.name.startswith("HappyArc")
    return files


def main():
    mk.reset_scene()
    res = (30, 44) if OLD else (40, 60)  # game grid / remaster: smooth under transparency, ~4.7k tris
    m = {
        "body": principled("Jelly", COL["Body"], rough=0.34, spec=0.3, transmission=0.38, ior=1.1, coat=0.12, emit=0.06),
        "white": principled("EyeWhite", COL["White"], rough=0.45, spec=0.3),
        "iris": principled("Iris", COL["Iris"], rough=0.4, spec=0.4),
        "shine": principled("Shine", COL["White"], emit=0.5),
        "brow": principled("Brow", COL["Brow"], rough=0.6),
        "dna": principled("Dna", COL["Core"], emit=4.0),
        "rung": principled("DnaRung", COL["Glow"], emit=2.5),
        "glow": glow_material("CoreGlow", COL["Glow"], 1.2, 1 - CFG["CoreGlow"]["Transparency"]),
        "bubble": principled("Bubble", COL["Bubble"], rough=0.2, spec=0.5, transmission=0.4),
    }
    body = make("Body", build_body(*res), "Body", m["body"], ref=parts("Body")[0])
    bvh = body_bvh(body)

    E = CFG["Eye"]
    for side, sn in ((-1, "L"), (1, "R")):
        eye = next(p for p in parts("Eye") if p["side"] == side)
        iris = next(p for p in parts("Iris") if p["side"] == side)
        sink = np.zeros(3) if OLD else frame_of(eye)[2] * EYE_SINK  # frame axis 2 points into the body
        make(f"Eye_{sn}", ellipsoid(rb(eye["p"]) + sink, frame_of(eye), np.array(eye["s"]) / 2), "Eye", m["white"], side, eye)
        make(f"Iris_{sn}", ellipsoid(rb(iris["p"]) + sink, frame_of(iris), np.array(iris["s"]) / 2, 16, 10), "Iris", m["iris"], side, iris)
        shines = [ellipsoid(rb(s["p"]) + sink, frame_of(s), np.array(s["s"]) / 2, 12, 6) for s in parts("Shine") if s["side"] == side]
        make(f"Shine_{sn}", merge(*shines), "Shine", m["shine"], side, next(s for s in parts("Shine") if s["side"] == side))

        A = CFG["HappyArc"]
        arc_ref = next(a for a in parts("HappyArc") if a["side"] == side)
        ex, ez = rb([side * E["X"], E["Y"], 0])[[0, 2]]
        if OLD:
            halves = [ellipsoid(rb(a["p"]), frame_of(a), np.array(a["s"]) / 2, 12, 8) for a in parts("HappyArc") if a["side"] == side]
            arc = make(f"HappyArc_{sn}", merge(*halves), "Arc", m["iris"], side, arc_ref)
        else:  # one smooth "^" lying on the face, thicker in the middle
            pts, rad = [], []
            for i in range(9):
                t = i / 8 * 2 - 1
                x = ex + t * A["Length"] * 0.62
                z = ez + 0.11 * (1 - t * t) - 0.02
                p, _ = on_surface(bvh, x, z, out=A["Thickness"] * 0.15)
                pts.append(p)
                rad.append(A["Thickness"] / 2 * (0.6 + 0.4 * (1 - t * t)))
            arc = make(f"HappyArc_{sn}", tube(pts, rad, 10), "Arc", m["iris"], side, arc_ref)
        arc.hide_render = True  # shown only on a closed happy eye

        W = CFG["Brow"]
        brow = next(p for p in parts("Brow") if p["side"] == side)
        if OLD:
            make(f"Brow_{sn}", ellipsoid(rb(brow["p"]), frame_of(brow), np.array(brow["s"]) / 2, 16, 8), "Brow", m["brow"], side, brow)
        else:  # soft tapered arch hugging the surface
            c = rb(brow["p"])
            pts, rad = [], []
            for i in range(9):
                t = i / 8 * 2 - 1
                x = c[0] + t * W["Size"][0] * 0.5
                z = c[2] + 0.035 * (1 - t * t) - 0.01 * t * side * -1  # outer end a touch lower
                r = W["Size"][1] / 2 * (0.55 + 0.45 * (1 - t * t) ** 0.6)
                p, _ = on_surface(bvh, x, z, out=r * 0.35)
                pts.append(p)
                rad.append(r)
            make(f"Brow_{sn}", tube(pts, rad, 10), "Brow", m["brow"], side, brow)

    D = CFG["Dna"]
    c = rb(D["Center"])
    if OLD:
        make("Dna", merge(*[ellipsoid(rb(p["p"]), frame_of(p), np.array(p["s"]) / 2, 10, 6)
                            for p in parts("DnaBall") + parts("DnaStrand")]), "Dna", m["dna"], ref=parts("DnaBall")[0])
        make("DnaRungs", merge(*[ellipsoid(rb(p["p"]), frame_of(p), np.array(p["s"]) / 2, 10, 6) for p in parts("DnaRung")]), "Dna", m["rung"], ref=parts("DnaBall")[0])
    else:  # continuous double helix (same turns, radius and height as the game), beads at the rungs
        strands, beads, rungs = [], [], []
        turn = math.pi * 1.5
        for strand in (0, 1):
            pts = []
            for i in range(19):
                t = i / 18
                a = t * turn + strand * math.pi
                pts.append(c + rb([math.cos(a) * D["Radius"], (-D["Height"] / 2 + D["Height"] * t), math.sin(a) * D["Radius"]]))
            strands.append(tube(pts, [D["Rung"] * 0.75] * len(pts), 8))
        for i in range(D["Levels"]):
            t = i / (D["Levels"] - 1)
            ends = [c + rb([math.cos(t * turn + s * math.pi) * D["Radius"], -D["Height"] / 2 + D["Height"] * t,
                            math.sin(t * turn + s * math.pi) * D["Radius"]]) for s in (0, 1)]
            beads += [ellipsoid(e, [np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0])], [D["Ball"] / 2] * 3, 10, 6) for e in ends]
            rungs.append(tube([ends[0], (ends[0] + ends[1]) / 2, ends[1]], [D["Rung"] / 2, D["Rung"] * 0.6, D["Rung"] / 2], 8))
        make("Dna", merge(*strands, *beads), "Dna", m["dna"], ref=parts("DnaBall")[0])
        make("DnaRungs", merge(*rungs), "Dna", m["rung"], ref=parts("DnaBall")[0])
    G = CFG["CoreGlow"]
    I3 = [np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0])]
    make("CoreGlow", ellipsoid(c, I3, rb(G["Size"]) * np.array([-1, 1, 1]) / 2, 16, 10), "Glow", m["glow"], ref=parts("CoreGlow")[0])
    make("Bubbles", merge(*[ellipsoid(rb(b[:3]), I3, [b[3] / 2] * 3, 10, 6) for b in CFG["Bubbles"]]), "Bubble", m["bubble"], ref=parts("Bubble")[0])

    tris = {}
    for o in OBJECTS:
        o.data.calc_loop_triangles()
        tris[o.name] = len(o.data.loop_triangles)
    height = max(v.co.z for v in body.data.vertices)
    print("[BabySlime]", "old" if OLD else "new", {"parts": len(OBJECTS), "triangles": sum(tris.values()), "body": tris["Body"],
                                                     "materials": len(bpy.data.materials), "height": round(height, 3)})
    print("[BabySlime] per part:", tris)
    assert abs(height - REF["height"]) < 0.06 or OLD, (height, REF["height"])  # same size as the game's slime

    tag = "Old" if OLD else ""
    os.makedirs(OUT, exist_ok=True)
    if not OLD:
        mk.export_fbx(os.path.join(OUT, "BabySlime.fbx"), OBJECTS)
    if "--no-render" not in ARGS:
        mk.studio(target_z=1.1, radius=1.4)
        sc = bpy.context.scene
        sc.cycles.samples = 32 if QUICK else 64  # denoised; transmission is slow on CPU
        sc.cycles.transparent_max_bounces = 16
        sc.cycles.transmission_bounces = 12
        r = 480 if QUICK else 1000
        views = {"front": (0, 6), "three_quarter": (-38, 12), "side": (-90, 6), "back": (180, 10)}
        if OLD:
            views = {"front": (0, 6), "three_quarter": (-38, 12)}
        mk.render_views(views, (0, 0, 1.1), 2.3 * 2.3, os.path.join(OUT, "renders"), f"BabySlime{tag}", res=r)
        if "--poses" in ARGS:
            sc.cycles.samples = 24 if QUICK else 64
            render_poses(os.path.join(OUT, "renders", "poses"), tag, 360 if QUICK else 480)
    if not OLD:
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "BabySlime.blend"), relative_remap=True)
    print("[BabySlime] done ->", OUT)


main()
