# Renders every action of a built creature as numbered PNG frames, for a quick look (or a GIF via gif.py).
#   blender --background --factory-startup --python blender/lib/anim_preview.py -- <file.blend> <out_dir> [fps] [res]
# Cycles at low samples, three-quarter view, the same studio as the stills.
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mutantkit as mk  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
blend, out = args[0], args[1]
fps = int(args[2]) if len(args) > 2 else 12
res = int(args[3]) if len(args) > 3 else 320
bpy.ops.wm.open_mainfile(filepath=blend)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.parent is rig)
h = max(v.co.z for v in mesh.data.vertices)
mk.studio(target_z=h * 0.47, radius=h * 0.55)
scene = bpy.context.scene
scene.cycles.samples = 12
mk.render_views({}, (0, 0, h * 0.5), h * 2.0, out, "none", res=res)  # sets up the camera
cam = scene.camera
a, e = math.radians(-30), math.radians(12)
target = (0, 0, h * 0.5)
pos = [target[0] + h * 2.0 * math.sin(a) * math.cos(e), target[1] - h * 2.0 * math.cos(a) * math.cos(e), target[2] + h * 2.0 * math.sin(e)]
cam.location = pos
cam.rotation_euler = mk._look_rotation([target[i] - pos[i] for i in range(3)])
for act in bpy.data.actions:
    mk.set_action(rig, act)
    step = max(1, round(scene.render.fps / fps))
    d = os.path.join(out, act.name)
    os.makedirs(d, exist_ok=True)
    for i, f in enumerate(range(int(act.frame_start), int(act.frame_end) + 1, step)):
        scene.frame_set(f)
        scene.render.filepath = os.path.join(d, f"{i:03d}.png")
        bpy.ops.render.render(write_still=True)
        mk._over_grey(scene.render.filepath)
    print("[preview]", act.name, i + 1, "frames")
