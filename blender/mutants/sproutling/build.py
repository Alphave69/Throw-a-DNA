# Sproutling (Uncommon, biome 1) — builds the model from scratch, textures, rig, renders, exports.
#   blender --background --factory-startup --python blender/mutants/sproutling/build.py -- [--quick] [--no-render]
# Outputs to assets/mutants/Sproutling/. Reference: concept.webp next to this file.
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "..", "lib"), HERE]
import mutantkit as mk
import anim  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
QUICK = "--quick" in ARGS
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "mutants", "Sproutling"))
TEX = 1024 if QUICK else 2048
HEIGHT = 2.9  # studs, top of the big crown leaf; close to Baby Slime (2.3) as an Uncommon pet
SCALE = [1.0]  # design units -> studs, set in main()

# Part ids (painter + density)
BODY, LEAF, CROWN, LEG, STEM, BUDSTALK, BUD, EYE = 1, 2, 3, 4, 5, 6, 7, 8

# --- palette (sRGB) -------------------------------------------------------------------------------
def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float) / 255


C = {
    "body": hexc("#F27C22"), "bodyTop": hexc("#F89A34"), "bodyLow": hexc("#CC5A1A"),
    "cream": hexc("#FCE9CB"), "creamShade": hexc("#F4D3A8"), "blush": hexc("#F09A78"),
    "mouth": hexc("#5A2816"),
    "leafBase": hexc("#C2410F"), "leafMid": hexc("#EC6C14"), "leafTip": hexc("#F9B22C"),
    "copper": hexc("#B4441C"), "vein": hexc("#A9431A"), "veinLight": hexc("#F6A24A"),
    "leg": hexc("#4A2A1A"), "legDark": hexc("#2E190F"), "legLight": hexc("#6A4129"),
    "stem": hexc("#C4521E"), "stemTop": hexc("#E06E26"), "bud": hexc("#F39A35"),
    "eye": hexc("#2C150B"), "eyeAmber": hexc("#B4601F"), "pupil": hexc("#130803"), "shine": hexc("#FFF9F0"),
}

# --- body ------------------------------------------------------------------------------------------
CY, CZ = 0.15, 1.2  # body centre (x = 0)
LIFT = 0.2  # 1.3.4: everything above the legs sits this much higher, so the paws show under the leaves


def body_point(th, ph):
    """th: azimuth, 0 = front (-Y), +90deg = right (+X); ph: polar angle from the top."""
    dx, dy, dz = math.sin(ph) * math.sin(th), -math.sin(ph) * math.cos(th), math.cos(ph)
    rx = 1.0
    ry = 0.95 if dy < 0 else 1.22
    if dz >= 0:
        z = 1.0 * dz * (1 - 0.2 * max(0.0, dy))  # the back slopes down behind the head
    else:
        z = -0.82 * abs(dz) ** 1.35  # flatter belly
    x, y = rx * dx, ry * dy
    y -= 0.08 * max(0.0, -dy) * max(0.0, dz + 0.25)  # face pushes forward a little
    k = 1 + 0.012 * math.sin(3 * th + 0.7) * math.sin(ph) + 0.008 * math.cos(5 * th + 2 * ph)  # organic asymmetry
    return np.array([x * k, CY + y * k, CZ + z * k])


def build_body(kit, nseg=44, nring=26):
    P = np.zeros((nring - 1, nseg, 3))
    for i in range(1, nring):
        ph = math.pi * i / nring
        for j in range(nseg):
            P[i - 1, j] = body_point(2 * math.pi * j / nseg, ph)
    kit.add_grid_surface(P, "Body", BODY, closed_u=True, poles=(body_point(0, 0), body_point(0, math.pi)))
    flat = P.reshape(-1, 3).tolist() + [body_point(0, 0).tolist(), body_point(0, math.pi).tolist()]
    n = nseg
    faces = []
    for i in range(nring - 2):
        for j in range(n):
            faces.append((i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n))
    top, bot = len(flat) - 2, len(flat) - 1
    for j in range(n):
        faces.append((top, j, (j + 1) % n))
        faces.append((bot, (nring - 2) * n + (j + 1) % n, (nring - 2) * n + j))
    return BVHTree.FromPolygons(flat, faces)


def surface(bvh, origin, direction):
    loc, nrm, _, _ = bvh.ray_cast(origin, direction)
    assert loc is not None, (origin, direction)
    n = np.array(nrm)
    if np.dot(n, direction) > 0:
        n = -n
    return np.array(loc), mk.unit(n)


def ring_point(bvh, az_deg, z):
    a = math.radians(az_deg)
    out = np.array([math.sin(a), -math.cos(a), 0.0])
    return surface(bvh, np.array([0, CY, z]) + out * 6, -out)


def ellipsoid(kit, fr, r, bone, part, idx=0, nseg=16, nring=10, local_attrs=False):
    """Ellipsoid in frame fr = (O, X, Y, Z) with radii r = (rx, ry, rz); eu/ev = local x/rx, y/ry."""
    O, X, Y, Z = fr
    M = np.stack([X, Y, Z], 1)
    P = np.zeros((nring - 1, nseg, 3))
    for i in range(1, nring):
        ph = math.pi * i / nring
        for j in range(nseg):
            th = 2 * math.pi * j / nseg
            # same orientation as the body grid: rows from +Z pole (front of the eye) to -Z
            d = np.array([math.sin(ph) * math.sin(th), -math.sin(ph) * math.cos(th), math.cos(ph)])
            P[i - 1, j] = d * r
    top, bot = np.array([0, 0, r[2]]), np.array([0, 0, -r[2]])
    attrs = {}
    if local_attrs:
        loc = np.vstack([P.reshape(-1, 3), top, bot])
        attrs = {"eu": loc[:, 0] / r[0], "ev": loc[:, 1] / r[1]}
        kit_attrs = {k: v[:-2] for k, v in attrs.items()}
        # add_grid_surface appends pole values from first/last entries; give exact values instead
        base = kit.add_grid_surface(P @ M.T + O, bone, part, closed_u=True, poles=(M @ top + O, M @ bot + O), idx=idx, **kit_attrs)
        n = len(P.reshape(-1, 3))
        kit.A["eu"][base + n], kit.A["ev"][base + n] = 0.0, 0.0
        kit.A["eu"][base + n + 1], kit.A["ev"][base + n + 1] = 0.0, 0.0
        return base
    return kit.add_grid_surface(P @ M.T + O, bone, part, closed_u=True, poles=(M @ top + O, M @ bot + O), idx=idx)


# --- leaves -----------------------------------------------------------------------------------------
# (bone, base height, azimuths, flare deg, length, width, curl)
# (bone, base height at the front, extra height at the back, azimuths, flare, length, width, curl)
RINGS = [
    ("Body", 0.84, 0.1, [30, 64, 98, 132, 164, 196, 228, 262, 296, 330], 30, 0.86, 0.7, 0.14),
    ("Body", 1.2, 0.25, [64, 98, 132, 164, 196, 228, 262, 296], 24, 0.98, 0.76, 0.14),
    ("Head", 1.58, 0.16, [80, 115, 150, 180, 210, 245, 280], 22, 0.9, 0.7, 0.14),
]


def build_leaves(kit, bvh, rng):
    idx = 0
    for ring_no, (bone, z, zb, azs, flare, length, width, curl) in enumerate(RINGS):
        for az in azs:
            idx += 1
            a = az + rng.uniform(-5, 5)
            back = (1 - math.cos(math.radians(a))) / 2
            zr = z + zb * back + rng.uniform(-0.04, 0.04)
            fl, spin = flare + rng.uniform(-6, 6), rng.uniform(-10, 10)
            L = length * rng.uniform(0.9, 1.08)
            W = width * rng.uniform(0.92, 1.06)
            # leaves beside the face turn their top toward the front, like petals around it
            roll = 38 * (1 - back) * math.copysign(1, math.sin(math.radians(a))) + rng.uniform(-6, 6)
            # a leaf that would cut a leg moves along the ring, opens outward or turns aside, as little as possible
            tries = sorted(((da, df, ds) for da in (0, -6, 6, -12, 12, -18, 18) for df in (0, 5, 10, 15, 20, 25)
                            for ds in (0, -8, 8, -16, 16, -24, 24)), key=lambda c: abs(c[0]) + c[1] + abs(c[2]) * 0.6)
            for da, df, ds in tries:
                p, n = ring_point(bvh, a + da, zr)
                down = np.array([0, 0, -1.0])
                t = mk.unit(down - n * np.dot(down, n))
                d = mk.unit(t * math.cos(math.radians(fl + df)) + n * math.sin(math.radians(fl + df)))
                d = mk.rotate(d, n, spin + ds)  # leaves do not all hang straight down
                fr = mk.frame(p - n * 0.05 - d * 0.08, d, mk.rotate(n, d, roll))
                args = (fr, L, W, 0.05, bone, LEAF, idx + ring_no * 100)
                kw = dict(nu=9, nv=3, curl=curl, droop=0.0, cup=-0.06, shape=0.6, wave=0.03, seed=idx)
                probe = mk.Kit()
                probe.add_leaf(*args, **kw)
                if not hits_legs(surface_samples(probe), bvh):
                    break
            else:
                raise AssertionError(f"leaf {idx} cannot clear the legs")
            kit.add_leaf(*args, **kw)


LEG_PROF = [(0, 0.0), (0.16, 0.0), (0.25, 0.03), (0.3, 0.1), (0.29, 0.18), (0.23, 0.3), (0.17, 0.45 + LIFT * 0.5),
            (0.15, 0.7 + LIFT), (0.14, 0.92 + LIFT), (0, 0.95 + LIFT)]  # chubby paw: (radius, height), revolved
LEG_TOP = 0.95 + LIFT
STRIDE, STEP_LIFT, CLEAR = 0.44, 0.2, 0.05  # walk sweep: Sproutling.Walk Stride 0.36, Lift 0.16 studs in design units; margin
JOINT = 0.06  # contacts this close to the body surface sit in the shadowed joint under the leaves


def surface_samples(kit, k=4):
    """Points spread over every face (the leaf grid is coarse: a leg can pass between its vertices)."""
    V = np.array(kit.V)
    w = np.array([(i / k, j / k) for i in range(k + 1) for j in range(k + 1 - i)])
    pts = []
    for f in kit.F:
        for a, b, c in ((f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1)):
            pts.append(V[a] + w[:, :1] * (V[b] - V[a]) + w[:, 1:] * (V[c] - V[a]))
    return np.vstack(pts)


def hits_legs(V, bvh):
    """True if a leaf's visible part (outside the body) enters the room a leg sweeps while walking:
    the leg's radius at that height (also lifted by a step), swinging along Y less near its top pivot."""
    V = V[V[:, 2] < 0.9]  # below the body's underside (before LIFT)
    out = np.array([np.dot(v - np.array(loc), nrm) > JOINT for v in V for loc, nrm, _, _ in [bvh.find_nearest(v)]], bool)
    V = V[out] if len(V) else V  # the sunk root and the shadowed leg joint under the body do not count
    if not len(V):
        return False
    h = V[:, 2] + LIFT  # height above the ground
    hs, rs = [p[1] for p in LEG_PROF[1:]], [p[0] for p in LEG_PROF[1:]]
    r = np.maximum(np.interp(h, hs, rs), np.interp(h - STEP_LIFT, hs, rs, left=rs[0])) + CLEAR
    sweep = STRIDE / 2 * np.clip((LEG_TOP - h) / LEG_TOP, 0, 1)
    lean = math.sin(math.radians(LEG_TILT)) * h  # legs splay outward toward the top
    for x, y in LEGS.values():
        dx = V[:, 0] - x - math.copysign(1, x) * lean
        dy = np.maximum(0, np.abs(V[:, 1] - y) - sweep)
        if (dx * dx + dy * dy < r * r).any():
            return True
    return False


def build_crown(kit, bvh):
    pts = np.array([[0.0, 0.12, 2.06], [0.0, 0.1, 2.28], [0.035, 0.07, 2.48], [0.015, 0.05, 2.66], [-0.03, 0.05, 2.78]])
    kit.add_tube(pts, [0.11, 0.09, 0.072, 0.062, 0.056], "Stem", STEM, sides=10, cap_end=True)
    tip = pts[-1]
    specs = [  # (bone, direction, top-normal hint, length, width, droop, idx)
        ("Leaf.L", (-0.7, 0.22, 0.68), (0.3, -0.6, 0.6), 1.38, 0.8, 0.3, 1),
        ("Leaf.R", (0.88, -0.1, 0.45), (-0.3, -0.7, 0.6), 1.0, 0.62, 0.26, 2),
    ]
    out = {}
    for bone, d, zh, L, W, droop, i in specs:
        d = mk.unit(d)
        fr = mk.frame(tip - d * 0.03, d, zh)
        kit.add_leaf(fr, L, W, 0.06, bone, CROWN, i, nu=14, nv=4, curl=0.18, droop=droop, cup=0.14, shape=0.62, wave=0.02, seed=i * 3)
        out[bone] = (tip, tip + d * L * 0.8)
    for side, bone in ((-1, "Bud.L"), (1, "Bud.R")):
        p, n = surface(bvh, np.array([side * 0.36, -0.28, 4.0]), np.array([0, 0, -1.0]))
        d = mk.unit(n + np.array([side * 0.2, -0.1, 0.5]))
        stalk = np.array([p - d * 0.06, p + d * 0.02, p + d * 0.06])
        kit.add_tube(stalk, [0.055, 0.05, 0.045], bone, BUDSTALK, sides=8, cap_end=False)
        ellipsoid(kit, mk.frame(p + d * 0.12, (1, 0, 0), d), (0.085, 0.085, 0.1), bone, BUD, nseg=10, nring=7)
        out[bone] = (p, p + d * 0.3)
    return pts, out


EYE_X, EYE_Z, EYE_R = 0.38, 1.44, (0.235, 0.29, 0.11)


def build_eyes(kit, bvh):
    out = {}
    for side, bone in ((-1, "Eye.L"), (1, "Eye.R")):
        p, n = surface(bvh, np.array([side * EYE_X, -6.0, EYE_Z]), np.array([0, 1.0, 0]))
        n = mk.unit(n * 0.7 + np.array([0, -1.0, 0]) * 0.3)  # look a bit more forward than the surface
        X = mk.unit(np.cross((0, 0, 1.0), n))
        X = -X if X[0] < 0 else X
        Y = np.cross(n, X)
        O = p - n * 0.055
        ellipsoid(kit, (O, X, Y, n), EYE_R, bone, EYE, idx=side, nseg=20, nring=12, local_attrs=True)
        out[bone] = (O, O + n * 0.25)
    return out


LEG_TILT = 6  # degrees, splayed outward at the top
LEGS = {"Leg.FL": (-0.36, -0.2), "Leg.FR": (0.36, -0.2), "Leg.BL": (-0.42, 0.62), "Leg.BR": (0.42, 0.62)}


def build_legs(kit):
    # chubby paw: round sole, widest at the toes, slimmer ankle, then into the body
    for i, (bone, (x, y)) in enumerate(LEGS.items()):
        tilt = math.radians(LEG_TILT if x > 0 else -LEG_TILT)
        R = np.array([[math.cos(tilt), 0, math.sin(tilt)], [0, 1, 0], [-math.sin(tilt), 0, math.cos(tilt)]])
        base = kit.add_revolve(LEG_PROF, (x, y, 0.0), bone, LEG, idx=i, sides=14, axis_tilt=R)
        # eu = angle around the leg from its front (-Y), for the toe grooves
        n = len(kit.V) - base
        for k in range(n):
            v = np.array(kit.V[base + k]) - np.array([x, y, 0])
            kit.A["eu"][base + k] = math.atan2(v[0], -v[1])


# --- painting ---------------------------------------------------------------------------------------
def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def paint(s):
    n = len(s["x"])
    x, y, z, part, idx = s["x"] / SCALE[0], s["y"] / SCALE[0], s["z"] / SCALE[0], s["part"], s["idx"]
    z = np.where(part == LEG, z, z - LIFT)  # design heights below are from before the lift
    lu, lv, side, eu, ev = s["lu"], s["lv"], s["side"], s["eu"], s["ev"]
    col = np.tile(C["body"], (n, 1))

    # body: warm gradient, cream owl-like face mask, blush, mouth, chest emblem
    b = part == BODY
    col[b] = mix(mix(C["bodyLow"], C["body"], smoothstep(0.35, 1.1, z[b])), C["bodyTop"], smoothstep(1.5, 2.0, z[b]))
    front = smoothstep(0.32, 0.45, -(y - CY))
    g = np.full(n, -9.0)
    for cx, cz, rx, rz in ((-0.38, 1.46, 0.45, 0.5), (0.38, 1.46, 0.45, 0.5), (0.0, 1.1, 0.66, 0.46)):
        g = np.maximum(g, 1 - np.sqrt(((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2))
    face = np.clip(g / 0.035, 0, 1) * front * b
    cream = mix(C["creamShade"], C["cream"], smoothstep(0.75, 1.25, z))
    col = mix(col, cream, face)
    for cx in (-0.6, 0.6):
        d = np.sqrt(((x - cx) / 0.15) ** 2 + ((z - 1.18) / 0.1) ** 2)
        col = mix(col, C["blush"], 0.4 * (1 - smoothstep(0.3, 1.0, d)) * face)
    m = np.full(n, 9.0)
    for cx in (-0.03, 0.03):
        r = np.sqrt((x - cx) ** 2 + (z - 1.19) ** 2)
        arc = np.abs(r - 0.03) + np.where(z > 1.19, 1, 0)
        m = np.minimum(m, arc)
    col = mix(col, C["mouth"], (1 - smoothstep(0.006, 0.011, m)) * face)

    # leaves: rust base -> orange -> golden tip, lighter rim, pinnate veins, darker underside
    lf = (part == LEAF) | (part == CROWN)
    if lf.any():
        u, v = lu[lf], lv[lf]
        lc = mix(mix(C["leafBase"], C["leafMid"], smoothstep(0.0, 0.45, u)), C["leafTip"], smoothstep(0.55, 1.0, u))
        lc = mix(lc, C["leafTip"], 0.45 * smoothstep(0.7, 1.0, np.abs(v)) * smoothstep(0.2, 0.6, u))
        lower = (part[lf] == LEAF) & (idx[lf] < 100)
        lc[lower] = mix(lc[lower], C["copper"], 0.45)
        rid = np.abs(v) < 0.045 + 0.03 * (1 - u)
        sv = u - 0.5 * np.abs(v)
        veins = (np.abs(((sv * 6.5) % 1) - 0.5) > 0.44) & (np.abs(v) > 0.05) & (np.abs(v) < 0.85) & (u > 0.08) & (u < 0.9)
        crown = part[lf] == CROWN
        lc = mix(lc, C["vein"], 0.55 * rid)
        lc = mix(lc, C["vein"], np.where(crown, 0.5, 0.32) * veins)
        rnd = np.sin(idx[lf] * 12.9898) * 0.5 + 0.5  # per-leaf tint variation
        lc = lc * (0.94 + 0.1 * rnd)[:, None]
        under = side[lf] < 0
        lc[under] = mix(lc[under], C["copper"], 0.5) * 0.85
        col[lf] = lc

    lg = part == LEG
    if lg.any():
        lcol = mix(C["legDark"], C["leg"], smoothstep(0.0, 0.18, z[lg]))
        lcol = mix(lcol, C["legLight"], 0.35 * smoothstep(0.2, 0.5, z[lg]))
        toe = (np.abs(np.abs(eu[lg]) - 0.38) < 0.05) & (z[lg] < 0.16) & (z[lg] > 0.01)
        lcol = mix(lcol, C["legDark"] * 0.7, 0.8 * toe)
        col[lg] = lcol

    st = (part == STEM) | (part == BUDSTALK)
    col[st] = mix(C["stem"], C["stemTop"], lu[st])
    col[part == BUD] = C["bud"]

    e = part == EYE
    if e.any():
        u, v = eu[e], ev[e]
        r = np.sqrt(u * u + v * v)
        ec = mix(C["eye"], C["eyeAmber"], smoothstep(0.05, -0.85, v) * 0.85)
        pup = np.sqrt((u / 0.55) ** 2 + ((v - 0.12) / 0.62) ** 2)
        ec = mix(ec, C["pupil"], 1 - smoothstep(0.85, 1.0, pup))
        ec = mix(ec, C["pupil"], smoothstep(0.86, 0.97, r))  # thin dark rim
        s1 = np.sqrt(((u + 0.3) / 0.26) ** 2 + ((v - 0.38) / 0.3) ** 2)
        s2 = np.sqrt(((u - 0.32) / 0.12) ** 2 + ((v + 0.3) / 0.12) ** 2)
        ec = mix(ec, C["shine"], 1 - smoothstep(0.85, 1.0, s1))
        ec = mix(ec, C["shine"], 0.9 * (1 - smoothstep(0.8, 1.0, s2)))
        col[e] = ec
    # fine organic variation, no flat plastic look
    col *= (1 + 0.035 * (1 - face) * np.sin(x * 23.1 + 1) * np.sin(y * 19.7) * np.sin(z * 21.3 + 2))[:, None]
    return col


# --- rig --------------------------------------------------------------------------------------------
def bones(crown, buds_eyes):
    b = [
        ("Root", (0, 0, 0), (0, 0, 0.4), None),
        ("Body", (0, CY, 0.7), (0, CY, 1.3), "Root"),
        ("Head", (0, 0.0, 1.3), (0, 0.0, 1.9), "Body"),
        ("Stem", tuple(crown[0]), tuple(crown[-1]), "Head"),
    ]
    for name, (h, t) in buds_eyes.items():
        parent = "Stem" if name.startswith("Leaf") else "Head"
        b.append((name, tuple(h), tuple(t), parent))
    for name, (x, y) in LEGS.items():
        b.append((name, (x, y, 0.85), (x, y, 0.08), "Body"))
    k, up = SCALE[0], np.array([0, 0, LIFT])
    b = [(nm, h if nm == "Root" else tuple(np.array(h) + up), t if nm == "Root" else tuple(np.array(t) + up), par) for nm, h, t, par in b]
    return [(nm, tuple(np.array(h) * k), tuple(np.array(t) * k), par) for nm, h, t, par in b]


def soft_head_weights(obj):
    """Body vertices blend Body -> Head with height so the head can turn without a crease."""
    me = obj.data
    part = np.zeros(len(me.vertices), np.float32)
    me.attributes["part"].data.foreach_get("value", part)
    gb, gh = obj.vertex_groups["Body"], obj.vertex_groups["Head"]
    for v in me.vertices:
        if part[v.index] == BODY:
            w = float(smoothstep(1.3, 1.8, np.array(v.co.z) / SCALE[0] - LIFT))
            gh.add([v.index], w, "REPLACE")
            gb.add([v.index], 1 - w, "REPLACE")


def check_motion(obj, rig, acts):
    """Paws must not cut through leaves in any action (every 2nd frame), and nothing may go below the floor."""
    worst = {}
    for act in acts:
        mk.set_action(rig, act)
        hits = 0
        for f in range(int(act.frame_start), int(act.frame_end) + 1, 2):
            bpy.context.scene.frame_set(f)
            hits += mk.part_overlaps(obj, "part", {LEG}, {LEAF, CROWN}, hide_in={BODY}, margin=JOINT)
        worst[act.name] = hits
    print("[Sproutling] paw/leaf triangle overlaps per action:", worst)
    bad = {k: v for k, v in worst.items() if v}
    assert not bad, f"paws cut through leaves: {bad}"


def main():
    rng = random.Random(7)
    mk.reset_scene()
    kit = mk.Kit()
    bvh = build_body(kit)
    build_leaves(kit, bvh, rng)
    crown, crown_bones = build_crown(kit, bvh)
    eye_bones = build_eyes(kit, bvh)
    V = np.array(kit.V)
    V[:, 2] += LIFT
    kit.V = V.tolist()
    build_legs(kit)
    V = np.array(kit.V)
    SCALE[0] = HEIGHT / V[:, 2].max()
    kit.V = (V * SCALE[0]).tolist()
    obj = mk.build_mesh(kit, "Sproutling")
    mk.unwrap(obj, density={BODY: 1.5, EYE: 3.0, LEAF: 0.75, CROWN: 1.0, LEG: 0.6, STEM: 0.8, BUD: 0.8, BUDSTALK: 0.5})

    pix, samples = mk.texel_samples(obj, TEX)
    rgb = np.zeros((TEX * TEX, 3), np.float32)
    filled = np.zeros(TEX * TEX, bool)
    rgb[pix] = paint(samples)
    filled[pix] = True
    rgb = mk.dilate(rgb, filled, TEX)
    ao = mk.bake_ao(obj, TEX, samples=16 if QUICK else 64)
    eye_px = np.zeros(TEX * TEX, bool)
    eye_px[pix[samples["part"] == EYE]] = True
    shade = np.where(eye_px, 0.88 + 0.12 * ao, 0.7 + 0.3 * ao)
    face_px = np.zeros(TEX * TEX, bool)
    face_px[pix[samples["part"] == BODY]] = True
    shade = np.where(face_px, np.maximum(shade, 0.8 + 0.2 * ao), shade)  # cream face stays clean
    albedo = mk.image_from_rgb("Sproutling_Albedo", rgb * shade[:, None], TEX)
    mk.save_png(albedo, os.path.join(OUT, "textures", "Sproutling_Albedo.png"))
    obj.data.materials.append(mk.matte_material("Sproutling", albedo))

    rig = mk.armature(obj, bones(crown, {**crown_bones, **eye_bones}), "SproutlingRig")
    soft_head_weights(obj)
    acts = mk.bake_actions(rig, anim.actions(rig))
    check_motion(obj, rig, acts)
    for act in acts:
        mk.export_anim_fbx(os.path.join(OUT, "animations", f"Sproutling_{act.name}.fbx"), rig, act)
    mk.set_action(rig, acts[0])  # the .blend opens on Idle
    bpy.context.scene.frame_set(0)
    info = mk.stats(obj)
    info["bones"] = len(rig.data.bones)
    info["height"] = max(v.co.z for v in obj.data.vertices)
    print("[Sproutling]", info)

    os.makedirs(OUT, exist_ok=True)
    mk.export_fbx(os.path.join(OUT, "Sproutling.fbx"), [obj, rig])
    if "--no-render" not in ARGS:
        k = SCALE[0]
        mk.studio(target_z=1.35 * k, radius=1.6 * k)
        bpy.context.scene.cycles.samples = 24 if QUICK else 96
        res = 480 if QUICK else 1000
        mk.render_views({"front": (0, 6), "three_quarter": (-38, 12), "side": (-90, 6), "back": (180, 10)},
                        (0, 0.1 * k, HEIGHT * 0.5), HEIGHT * 2.3, os.path.join(OUT, "renders"), "Sproutling", res=res)
    albedo.pack()  # the .blend opens with its texture even if moved
    bpy.context.preferences.filepaths.save_version = 0  # no Sproutling.blend1 backups
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Sproutling.blend"), relative_remap=True)
    print("[Sproutling] done ->", OUT)


main()
