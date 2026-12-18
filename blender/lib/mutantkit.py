# Mutant Kit: shared Blender pipeline for Throw DNA for Mutants creatures.
# Works in full Blender (blender.exe --background --python ...) and in the `bpy` Python module.
# Geometry is generated with numpy, then turned into one skinned, UV-mapped, textured mesh:
#   Kit.add_* (parts)  ->  build_mesh  ->  unwrap  ->  paint (numpy, per texel)  ->  bake AO
#   ->  material  ->  armature (rigid part weights)  ->  renders  ->  .blend + FBX + PNG.
# Units: 1 Blender unit = 1 Roblox stud. Ground at z = 0, the creature faces -Y.
import math
import os

import bpy
import numpy as np

# Per-vertex float attributes every part carries (0 when unused). The painter reads them per texel.
ATTRS = ("part", "idx", "lu", "lv", "side", "eu", "ev")


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def frame(origin, x, z_hint):
    """Right-handed frame: X along x, Z as close to z_hint as possible, Y = Z x X."""
    x = unit(x)
    z = unit(np.asarray(z_hint, float) - x * np.dot(z_hint, x))
    return np.asarray(origin, float), x, np.cross(z, x), z


def rotate(v, axis, deg):
    """Rodrigues rotation of v about a unit axis."""
    a = math.radians(deg)
    axis = unit(axis)
    return v * math.cos(a) + np.cross(axis, v) * math.sin(a) + axis * np.dot(axis, v) * (1 - math.cos(a))


class Kit:
    """Accumulates parts of one creature into a single mesh with bone groups and paint attributes."""

    def __init__(self):
        self.V, self.F, self.bone = [], [], []
        self.A = {k: [] for k in ATTRS}

    def add(self, verts, faces, bone, part, idx=0, **attrs):
        base = len(self.V)
        verts = np.asarray(verts, float)
        n = len(verts)
        self.V.extend(verts.tolist())
        self.F.extend([tuple(base + i for i in f) for f in faces])
        self.bone.extend([bone] * n)
        for k in ATTRS:
            if k == "part":
                vals = np.full(n, part, float)
            elif k == "idx":
                vals = np.full(n, idx, float)
            else:
                vals = np.asarray(attrs.get(k, np.zeros(n)), float)
            self.A[k].extend(vals.tolist())
        return base

    # --- shapes -------------------------------------------------------------------------------

    def add_grid_surface(self, P, bone, part, closed_u=False, poles=None, idx=0, **attrs):
        """Quad surface from a (rows, cols, 3) grid. closed_u wraps the columns; poles = (top, bottom)
        points closing the first and last rows with triangle fans."""
        rows, cols = P.shape[0], P.shape[1]
        verts = P.reshape(-1, 3)
        faces = []
        cc = cols if closed_u else cols - 1
        for i in range(rows - 1):
            for j in range(cc):
                a, b = i * cols + j, i * cols + (j + 1) % cols
                c, d = (i + 1) * cols + (j + 1) % cols, (i + 1) * cols + j
                faces.append((a, d, c, b))
        extra = {k: list(np.asarray(v, float).reshape(-1)) for k, v in attrs.items()}
        if poles is not None:
            top, bot = poles
            nt = len(verts)
            verts = np.vstack([verts, top, bot])
            for j in range(cc):
                faces.append((nt, j, (j + 1) % cols))
                faces.append((nt + 1, (rows - 1) * cols + (j + 1) % cols, (rows - 1) * cols + j))
            for k in extra:
                if len(extra[k]) == nt:  # callers may pass pole values themselves
                    extra[k] = extra[k] + [extra[k][0], extra[k][-1]]
        return self.add(verts, faces, bone, part, idx, **extra)

    def add_leaf(self, fr, length, width, thick, bone, part, idx, nu=9, nv=3, curl=0.15, droop=0.0,
                 cup=0.0, fold=0.0, shape=0.6, wave=0.0, seed=0.0):
        """Closed, curved leaf shell: top and bottom surfaces meet at the rim, base and tip.
        fr = (origin, X along the leaf, Y across, Z top normal). lu 0..1 base->tip, lv -1..1, side +1 top / -1 bottom."""
        O, X, Y, Z = fr
        us = np.linspace(0, 1, nu + 1)
        vs = np.linspace(-1, 1, 2 * nv + 1)
        U, Vv = np.meshgrid(us, vs, indexing="ij")
        # ovate outline: rounded base, widest a little below the middle, pointed tip (shape = roundness)
        hw = width / 2 * np.maximum(np.sin(math.pi * U), 0.0) ** shape * (1.12 - 0.24 * U) + width * 0.012
        h = length * (curl * U ** 2 - droop * U ** 3) + cup * width * (Vv ** 2) - fold * width * np.abs(Vv)
        h = h + wave * width * np.sin(U * 9 + seed) * Vv ** 2
        t = thick * (1 - Vv ** 2) * np.sqrt(np.clip(4 * U * (1 - U), 0, 1)) * 0.5
        lx, ly = U * length, Vv * hw

        def world(zoff):
            return O + lx[..., None] * X + ly[..., None] * Y + (h + zoff)[..., None] * Z

        top, bot = world(t), world(-t)
        # vertex table: all top vertices, plus bottom vertices where the shell is open (t > 0)
        n_u, n_v = U.shape
        tid = np.arange(n_u * n_v).reshape(n_u, n_v)
        bid = tid.copy()
        verts = list(top.reshape(-1, 3))
        side = [1.0] * len(verts)
        lu, lv = list(U.reshape(-1)), list(Vv.reshape(-1))
        for i in range(n_u):
            for j in range(n_v):
                if t[i, j] > 1e-9:
                    bid[i, j] = len(verts)
                    verts.append(bot[i, j])
                    side.append(-1.0)
                    lu.append(U[i, j])
                    lv.append(Vv[i, j])
        faces = []
        for i in range(n_u - 1):
            for j in range(n_v - 1):
                faces.append((tid[i, j], tid[i + 1, j], tid[i + 1, j + 1], tid[i, j + 1]))
                faces.append((bid[i, j], bid[i, j + 1], bid[i + 1, j + 1], bid[i + 1, j]))
        return self.add(verts, faces, bone, part, idx, lu=lu, lv=lv, side=side)

    def add_tube(self, pts, radii, bone, part, idx=0, sides=8, cap_end=True, up=(0, 0, 1)):
        """Tube along points with per-point radius; cap_end closes the start (flat, inside the body)
        and the end (rounded). lu runs 0..1 along it."""
        pts = np.asarray(pts, float)
        n = len(pts)
        rings = []
        a = None
        for i in range(n):
            d = unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
            # parallel transport: keep the ring's reference axis from twisting along the tube
            ref = np.cross(d, up) if a is None else a - d * np.dot(a, d)
            if np.linalg.norm(ref) < 1e-6:
                ref = np.cross(d, (1, 0, 0))
            a = unit(ref)
            b = np.cross(d, a)
            # negative angle: rows x columns then wind outward like the sphere grid
            ring = [pts[i] + radii[i] * (math.cos(-2 * math.pi * k / sides) * a + math.sin(-2 * math.pi * k / sides) * b) for k in range(sides)]
            rings.append(ring)
        P = np.array(rings)
        lu = np.repeat(np.linspace(0, 1, n), sides)
        poles = None
        if cap_end:
            d = unit(pts[-1] - pts[-2])
            tip = pts[-1] + d * radii[-1] * 0.8
            poles = (pts[0], tip)  # first row = start, last row = end
            lu = np.concatenate([lu, [0.0, 1.0]])
        return self.add_grid_surface(P, bone, part, closed_u=True, poles=poles, idx=idx, lu=lu)

    def add_revolve(self, profile, centre, bone, part, idx=0, sides=12, axis_tilt=None):
        """Surface of revolution around +Z from a (radius, z) profile; first/last points on the axis
        become poles. axis_tilt: optional 3x3 matrix applied around centre."""
        prof = np.asarray(profile, float)
        inner = prof[1:-1]
        ang = np.linspace(0, 2 * math.pi, sides, endpoint=False)
        P = np.zeros((len(inner), sides, 3))
        P[..., 0] = inner[:, 0:1] * np.cos(ang)
        P[..., 1] = inner[:, 0:1] * np.sin(ang)
        P[..., 2] = inner[:, 1:2]
        top = np.array([0, 0, prof[-1, 1]])
        bot = np.array([0, 0, prof[0, 1]])
        # rows run bottom -> top here; reverse so the grid winds outward like the sphere grid
        P = P[::-1]
        if axis_tilt is not None:
            M = np.asarray(axis_tilt)
            P = P @ M.T
            top, bot = M @ top, M @ bot
        c = np.asarray(centre, float)
        lu = np.repeat(np.linspace(1, 0, len(inner)), sides)
        lu = np.concatenate([lu, [1.0, 0.0]])
        return self.add_grid_surface(P + c, bone, part, closed_u=True, poles=(top + c, bot + c), idx=idx, lu=lu)


# --- Blender objects ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build_mesh(kit, name, sharp_angle=60.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(kit.V, [], kit.F)
    mesh.validate()
    for k in ATTRS:
        a = mesh.attributes.new(k, "FLOAT", "POINT")
        a.data.foreach_set("value", np.asarray(kit.A[k], np.float32))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), bool))
    if hasattr(mesh, "set_sharp_from_angle"):
        mesh.set_sharp_from_angle(angle=math.radians(sharp_angle))
    for bone in sorted(set(kit.bone)):
        g = obj.vertex_groups.new(name=bone)
        g.add([i for i, b in enumerate(kit.bone) if b == bone], 1.0, "REPLACE")
    mesh.update()
    return obj


def _activate(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def unwrap(obj, density=None, margin=0.004):
    """Smart UV project, equal texel density, then per-part density factors {part: factor}, then pack."""
    _activate(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    me = obj.data
    if density:
        part = np.zeros(len(me.vertices), np.float32)
        me.attributes["part"].data.foreach_get("value", part)
        lv = np.zeros(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", lv)
        uv = np.zeros(len(me.loops) * 2, np.float32)
        me.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        f = np.ones(len(me.loops), np.float32)
        for p, s in density.items():
            f[part[lv] == p] = s
        uv *= f[:, None]
        me.uv_layers.active.data.foreach_set("uv", uv.reshape(-1))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


def texel_samples(obj, size):
    """Rasterises every triangle into UV space. Returns (pixel index array, dict of per-texel values):
    position x/y/z, the per-vertex ATTRS interpolated, plus 'part'/'idx' rounded per triangle."""
    me = obj.data
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    tl = np.zeros(nt * 3, np.int32)
    me.loop_triangles.foreach_get("loops", tl)
    tv = np.zeros(nt * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", tv)
    tl, tv = tl.reshape(-1, 3), tv.reshape(-1, 3)
    uv = np.zeros(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * size - 0.5
    co = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    vals = {"x": co[:, 0], "y": co[:, 1], "z": co[:, 2]}
    for k in ATTRS:
        a = np.zeros(len(me.vertices), np.float32)
        me.attributes[k].data.foreach_get("value", a)
        vals[k] = a
    pix, bary, tri = [], [], []
    for t in range(nt):
        p = uv[tl[t]]
        x0, x1 = int(max(0, math.floor(p[:, 0].min()))), int(min(size - 1, math.ceil(p[:, 0].max())))
        y0, y1 = int(max(0, math.floor(p[:, 1].min()))), int(min(size - 1, math.ceil(p[:, 1].max())))
        if x0 > x1 or y0 > y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if abs(d) < 1e-12:
            continue
        a = ((p[1, 1] - p[2, 1]) * (gx - p[2, 0]) + (p[2, 0] - p[1, 0]) * (gy - p[2, 1])) / d
        b = ((p[2, 1] - p[0, 1]) * (gx - p[2, 0]) + (p[0, 0] - p[2, 0]) * (gy - p[2, 1])) / d
        c = 1 - a - b
        e = -0.02  # a hair outside the edge so neighbouring triangles leave no gaps
        m = (a >= e) & (b >= e) & (c >= e)
        if not m.any():
            continue
        pix.append((gy * size + gx)[m])
        bary.append(np.stack([a[m], b[m], c[m]], 1))
        tri.append(np.full(m.sum(), t, np.int32))
    pix = np.concatenate(pix)
    bary = np.clip(np.concatenate(bary), 0, 1)
    bary /= bary.sum(1, keepdims=True)
    tri = np.concatenate(tri)
    out = {}
    for k, a in vals.items():
        v3 = a[tv[tri]]
        out[k] = (v3 * bary).sum(1)
    out["part"] = np.round(vals["part"][tv[tri, 0]])
    out["idx"] = np.round(vals["idx"][tv[tri, 0]])
    return pix, out


def dilate(rgb, filled, size, steps=12):
    img = rgb.reshape(size, size, -1).copy()
    m = filled.reshape(size, size).astype(np.float32)
    for _ in range(steps):
        acc = np.zeros_like(img)
        cnt = np.zeros((size, size), np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(np.roll(img * m[..., None], dy, 0), dx, 1)
            cnt += np.roll(np.roll(m, dy, 0), dx, 1)
        grow = (m == 0) & (cnt > 0)
        img[grow] = acc[grow] / cnt[grow][:, None]
        m[grow] = 1
    return img.reshape(-1, img.shape[-1])


def image_from_rgb(name, rgb, size):
    img = bpy.data.images.get(name) or bpy.data.images.new(name, size, size, alpha=False)
    rgba = np.ones((size * size, 4), np.float32)
    rgba[:, :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(rgba.reshape(-1))
    img.update()
    return img


def srgb_to_linear(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def bake_ao(obj, size, samples=64, distance=0.6):
    """Cycles AO bake into the active UV map. Returns a (size*size,) float array (1 = open)."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    img = bpy.data.images.new("AO_bake", size, size, alpha=False, float_buffer=True)
    mat = bpy.data.materials.new("AO_tmp")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    mat.node_tree.nodes.active = node
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if bpy.context.scene.world is None:
        bpy.context.scene.world = bpy.data.worlds.new("World")
    bpy.context.scene.world.light_settings.distance = distance
    _activate(obj)
    bpy.ops.object.bake(type="AO", margin=8, use_clear=True)
    px = np.zeros(size * size * 4, np.float32)
    img.pixels.foreach_get(px)
    obj.data.materials.clear()
    bpy.data.materials.remove(mat)
    bpy.data.images.remove(img)
    return px.reshape(-1, 4)[:, 0]


def save_png(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def matte_material(name, image, roughness=0.72, specular=0.25):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    for key in ("Specular IOR Level", "Specular"):
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value = specular
            break
    return mat


def armature(obj, bones, name="Rig"):
    """bones: list of (name, head, tail, parent). The mesh's vertex groups already carry the bone names
    (rigid part weights), so it is skinned as soon as the modifier is added."""
    arm_data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm)
    _activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    for bname, head, tail, parent in bones:
        b = eb.new(bname)
        b.head, b.tail = head, tail
        if parent:
            b.parent = eb[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.parent = arm
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    return arm


# --- renders ------------------------------------------------------------------------------------

def studio(target_z, radius):
    """Neutral grey backdrop, soft key/fill/rim area lights, floor that catches soft shadows."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.42, 0.42, 0.44, 1)
    bg.inputs["Strength"].default_value = 0.4
    # shadow-catcher floor on a transparent film; render_views lays it over a flat neutral grey
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
    scene.render.film_transparent = True

    def area(name, loc, energy, size, color=(1, 1, 1)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size, light.color = energy, size, color
        o = bpy.data.objects.new(name, light)
        scene.collection.objects.link(o)
        o.location = loc
        d = np.array([0, 0, target_z]) - np.array(loc)
        o.rotation_euler = _look_rotation(d)
        return o

    r = radius
    area("Key", (-2.2 * r, -3.0 * r, target_z + 2.6 * r), 420 * r * r / 4, 3.0 * r, (1.0, 0.97, 0.92))
    area("Fill", (3.0 * r, -2.2 * r, target_z + 0.8 * r), 150 * r * r / 4, 4.0 * r, (0.92, 0.95, 1.0))
    area("Rim", (0.8 * r, 3.2 * r, target_z + 2.2 * r), 350 * r * r / 4, 2.5 * r)


def _look_rotation(direction):
    from mathutils import Vector
    return Vector(direction).to_track_quat("-Z", "Y").to_euler()


def render_views(views, target, distance, out_dir, prefix, res=900, lens=60):
    """views: {name: azimuth_degrees (0 = front, from -Y), elevation_degrees}."""
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = lens
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = scene.render.resolution_y = res
    scene.render.image_settings.file_format = "PNG"
    files = []
    for name, (az, el) in views.items():
        a, e = math.radians(az), math.radians(el)
        pos = np.array(target) + distance * np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])
        cam.location = pos
        cam.rotation_euler = _look_rotation(np.array(target) - pos)
        path = os.path.join(out_dir, f"{prefix}_{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        _over_grey(path)
        files.append(path)
    return files


def _over_grey(path, grey=0.78):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.zeros(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    a = px[:, 3:4]
    px[:, :3] = px[:, :3] * a + grey * (1 - a)  # pixels are straight alpha, display values
    px[:, 3] = 1
    img.pixels.foreach_set(px.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def export_fbx(path, objects):
    """FBX for Roblox: -Y in Blender (the face) becomes -Z in Roblox, Z up becomes Y up."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for o in bpy.context.scene.objects:
        o.select_set(o in objects)
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"ARMATURE", "MESH"},
        axis_forward="Z", axis_up="Y", apply_unit_scale=True, add_leaf_bones=False,
        bake_anim=False, mesh_smooth_type="FACE", use_mesh_modifiers=False,
        path_mode="COPY", embed_textures=True,  # one file for the Roblox 3D Importer
    )


def stats(obj):
    me = obj.data
    me.calc_loop_triangles()
    return {"vertices": len(me.vertices), "triangles": len(me.loop_triangles), "materials": len(me.materials)}
