# Both mutants in one Blender scene at their real sizes, same lights and camera.
#   blender --background --factory-startup --python blender/lib/pair.py -- <a.blend> <b.blend> <out_dir>
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mutantkit as mk  # noqa: E402

a, b, out = sys.argv[sys.argv.index("--") + 1:][:3]
mk.reset_scene()
for path, dx in ((a, -1.7), (b, 1.7)):
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = [n for n in src.objects if n not in ("Cam",) and not n.startswith(("Key", "Fill", "Rim", "Plane"))]
    for o in dst.objects:
        if o is None or o.type not in ("MESH", "ARMATURE"):
            continue
        bpy.context.scene.collection.objects.link(o)
        if o.parent is None:
            o.location.x += dx
        if o.name.startswith("HappyArc"):
            o.hide_render = True
mk.studio(target_z=1.3, radius=2.6)
bpy.context.scene.cycles.samples = 96
mk.render_views({"front": (0, 6), "three_quarter": (-30, 10)}, (0, 0, 1.3), 9.5, out, "Pair", res=1200)
