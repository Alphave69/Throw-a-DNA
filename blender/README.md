# Blender pipeline for mutants

Concept art → Blender (Python script) → 3D model → materials/texture → renders → **approval** → animations → FBX export → Roblox.

Every mutant is **rebuilt from source** by one script: nothing is modelled by hand in the UI, so a model can be regenerated, tweaked by numbers and reviewed in git. The `.blend` file is an output (for inspection and manual touch-ups), not the source of truth.

## Layout

| Path | What |
|---|---|
| `blender/lib/mutantkit.py` | shared kit: leaves, tubes, surfaces of revolution, ellipsoids; one mesh with bone groups; UV unwrap with per-part texel density; texture painting per texel (numpy); Cycles AO bake; matte material; armature; studio renders; FBX export |
| `blender/lib/selftest.py` | checks bpy: mesh edit, UV, Cycles render, `.blend` save, FBX export (writes only to the temp folder) |
| `blender/lib/sheet.py` | contact sheet: concept crop above the renders (plain Python + Pillow, optional) |
| `blender/mutants/<name>/build.py` | the mutant: shape, parts, palette, painter, bones |
| `blender/mutants/<name>/concept.*` | approved concept art (reference) |
| `blender/run.ps1` | Windows runner: finds `blender.exe` (Steam libraries included), self-test, builds |
| `assets/mutants/<Name>/<Name>.blend` | editable result: mesh, rig, material, packed texture, studio lights and camera |
| `assets/mutants/<Name>/<Name>.fbx` | Roblox export: skinned mesh + bones, texture embedded |
| `assets/mutants/<Name>/textures/` | baked colour texture (colour + soft ambient occlusion) |
| `assets/mutants/<Name>/renders/` | front, three-quarter, side, back |

## Running

Windows (PowerShell, from the repo folder):

```powershell
.\blender\run.ps1 -SelfTest
.\blender\run.ps1 sproutling -Quick     # ~30 s preview
.\blender\run.ps1 sproutling            # full: 2048 texture, 1000 px renders (several minutes on CPU)
```

`run.ps1` looks for Blender in this order: `-Blender <path>`, `$env:BLENDER_EXE`, every Steam library from `steamapps\libraryfolders.vdf` (`<lib>\steamapps\common\Blender\blender.exe`), `C:\Program Files\Blender Foundation\*`, `PATH`. Blender is started with `--background --factory-startup`: your preferences, add-ons and scenes are neither loaded nor changed.

Directly: `blender --background --factory-startup --python blender/mutants/sproutling/build.py -- [--quick] [--no-render]`.

Without a Blender install (Linux/CI): `python3.11 -m venv venv && venv/bin/pip install "bpy==4.5.*"`, then `venv/bin/python blender/mutants/sproutling/build.py`. This is how the files in `assets/mutants/` were produced (Blender 4.5.18 LTS as a Python module); the Sproutling build also runs unchanged on `bpy==5.3.1` (Python 3.13), the version of the Steam install the self-test passed on. EEVEE needs a GPU/OpenGL there, so renders use Cycles on the CPU.

## How a model is made (standard for every mutant)

1. **Shape in code**: the body is a deformed sphere grid (`body_point`) with organic asymmetry; leaves, petals, horns, tails are generated shells (`Kit.add_leaf`), tubes, surfaces of revolution — not stock primitives glued together. Parts sink into the body so there are no visible seams; AO hides the joins.
2. **One mesh, one material, one texture**: cheap to draw many times in Roblox. Per-vertex attributes (part id, leaf u/v, top/bottom side, eye-local coordinates) let the painter draw veins, gradients, eyes, mouth and face patterns per texel.
3. **UV**: Smart UV Project, equal texel density, then per-part density (eyes ×3, body ×1.5, hidden undersides less), packed.
4. **Texture**: painted in numpy, AO baked with Cycles and multiplied in softly, so the look survives Roblox's lighting without SurfaceAppearance. Matte: roughness 0.72, low specular.
5. **Rig**: bones exist from the start; vertex groups are named after bones (rigid parts, soft Body→Head blend), ready for animation.
6. **Iterate**: render front / three-quarter / side / back, compare with the concept on a contact sheet, fix numbers, render again.
7. **Approval → animation → export**.

### Colour mutations
The painter takes its colours from the `C` palette dictionary at the top of `build.py`. A mutation recolour is the same script with another palette (or a hue shift of the albedo) → another texture; the mesh and rig are shared.

### Budgets (Roblox)
≤ 12k triangles per mutant, 1 material, 1 texture (Roblox shows at most 1024², the 2048 bake is downscaled on upload), ≤ 20 bones, 1 stud = 1 Blender unit, pivot at the ground between the paws, the face looks along −Y in Blender (−Z / LookVector in Roblox).

## Importing into Roblox Studio (needs you, once per model)

1. Studio → **Avatar** tab (or Home) → **Import 3D** → `assets/mutants/Sproutling/Sproutling.fbx`.
2. In the import window: keep **Rig** (skinned), check that the preview shows the orange texture; if the size is wrong, set *File Dimensions → Scale Unit* to **Stud** (the model is 2.9 studs tall).
3. Import: you get a Model with a MeshPart (+ texture) and Bones. Studio uploads the mesh and texture to **your** account — those are the real asset IDs (none are made up here).
4. Check: `Model:GetExtentsSize()` ≈ (2.4, 2.9, 2.2), the face looks along the model's LookVector (−Z). If it looks backwards, rotate the import by 180° in the importer (axis conversion could not be checked without Studio).
5. Right-click the Model → **Save to File…** → `assets/mutants/Sproutling/Sproutling.rbxm` and commit it. The next phase loads this template through Rojo and makes `MutantVisuals` clone it (scaled per size tier) instead of the procedural fallback.

## Blender MCP (optional)

[blender-mcp](https://github.com/ahujasid/blender-mcp) is a Blender add-on + a local MCP server that lets Claude drive an open Blender scene and see viewport screenshots. It only works when Claude Code runs on the same computer as Blender (not in a cloud session) and needs `uv` plus the add-on installed. It also executes arbitrary Python inside Blender. The script pipeline above already covers building, rendering and checking, so MCP is a convenience for interactive tweaking, not a requirement. Not installed — ask first.
