# Blender pipeline self-test: bpy works, a mesh can be built, edited, saved, rendered and exported.
# Writes only to the system temp folder; never touches your own .blend files.
import os
import tempfile

import bpy

out = os.path.join(tempfile.gettempdir(), "throwdna_blender_selftest")
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
print("[selftest] Blender", bpy.app.version_string)
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8)
obj = bpy.context.object
obj.modifiers.new("Subsurf", "SUBSURF")
obj.data.vertices[0].co.z += 0.3  # edit
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.smart_project()
bpy.ops.object.mode_set(mode="OBJECT")
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 4
scene.render.resolution_x = scene.render.resolution_y = 64
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.location = (0, -6, 0)
cam.rotation_euler = (1.5708, 0, 0)
scene.camera = cam
scene.render.filepath = os.path.join(out, "render.png")
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "selftest.blend"))
bpy.ops.export_scene.fbx(filepath=os.path.join(out, "selftest.fbx"))
for f in ("render.png", "selftest.blend", "selftest.fbx"):
    p = os.path.join(out, f)
    assert os.path.getsize(p) > 0, p
print("[selftest] OK: mesh edit, UV, Cycles render, .blend save, FBX export ->", out)
