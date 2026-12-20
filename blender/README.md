# Blender pipeline for mutants

Concept art → Blender (Python script) → 3D model → materials/texture → renders → **approval** → animations → FBX export → Roblox.

Every mutant is **rebuilt from source** by one script: nothing is modelled by hand in the UI, so a model can be regenerated, tweaked by numbers and reviewed in git. The `.blend` file is an output (for inspection and manual touch-ups), not the source of truth.

## Layout

| Path | What |
|---|---|
| `blender/lib/mutantkit.py` | shared kit: leaves, tubes, surfaces of revolution, ellipsoids; one mesh with bone groups; UV unwrap with per-part texel density; texture painting per texel (numpy); Cycles AO bake; matte material; armature; studio renders; FBX export |
| `blender/lib/selftest.py` | checks bpy: mesh edit, UV, Cycles render, `.blend` save, FBX export (writes only to the temp folder) |
| `blender/lib/sheet.py` | contact sheet: concept crop above the renders (plain Python + Pillow, optional) |
| `blender/lib/anim_preview.py` | renders every action of a built `.blend` as PNG frames (Cycles, low samples) |
| `blender/lib/pair.py` | both mutants in one scene at their real sizes → `assets/mutants/renders/Pair_*.png` |
| `blender/lib/gif.py` | frames → one looping GIF per action + a 6-frames-per-action sheet (plain Python + Pillow) |
| `blender/mutants/sproutling/anim.py` | Sproutling's 9 actions as functions of time, baked to keyframes |
| `blender/mutants/babyslime/reference.json` | the in-game Baby Slime: config, all 40 parts at rest, SlimeRig poses (from `dump_reference.luau`) |
| `blender/mutants/babyslime/dump_reference.luau` | Lune script that regenerates `reference.json` from the game code |
| `blender/mutants/<name>/build.py` | the mutant: shape, parts, palette, painter, bones |
| `blender/mutants/<name>/concept.*` | approved concept art (reference) |
| `blender/run.ps1` | Windows runner: finds `blender.exe` (Steam libraries included), self-test, builds |
| `assets/mutants/<Name>/<Name>.blend` | editable result: mesh, rig, material, packed texture, studio lights and camera |
| `assets/mutants/<Name>/<Name>.fbx` | Roblox export: skinned mesh + bones, texture embedded |
| `assets/mutants/<Name>/textures/` | baked colour texture (colour + soft ambient occlusion) |
| `assets/mutants/<Name>/renders/` | front, three-quarter, side, back (+ `anim/` previews, Baby Slime `poses/`) |
| `assets/mutants/<Name>/animations/` | one armature-only FBX per action (Sproutling) |

## Running

Windows (PowerShell, from the repo folder):

```powershell
.\blender\run.ps1 -SelfTest
.\blender\run.ps1 sproutling -Quick     # ~30 s preview
.\blender\run.ps1 sproutling            # full: 2048 texture, 1000 px renders (several minutes on CPU)
.\blender\run.ps1 babyslime             # Baby Slime remaster (~2 min)
```

Extras (directly, any OS): `build.py -- --poses` (Baby Slime: renders every SlimeRig pose on the new model), `build.py -- --old` (Baby Slime: renders the current in-game geometry for comparison), `blender --background --factory-startup --python blender/lib/anim_preview.py -- assets/mutants/Sproutling/Sproutling.blend <frames_dir> 10 320`, then `python blender/lib/gif.py <frames_dir> assets/mutants/Sproutling/renders/anim Sproutling 10`.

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

### Animations (Sproutling)
`anim.py` describes each action as a function of time (a few readable controls: hop, crouch, head turn, eye width/height, eye roll, crown leaves up/down); `mutantkit.bake_actions` keys every frame at 30 fps into one Blender Action per name: **Idle** (4 s loop: breathing, two blinks, look left/right, crown sway), **Walk** (0.6 s trot cycle in place, diagonal pairs, planted paws never slide: stance speed = body speed, Stride/Lift/Bob/Roll from `CreatureConfig` Sproutling.Walk), **Happy** (two hops, squint-smile, flapping leaves, soft landing), **Curious** (head tilt + lean, wider eyes, leaf twitch), **Surprised** (jolt, wide eyes, raised leaves, wobble that dies out), **Angry** (frowning tilted eyes, lowered head, trembling), **Sad** (drooping head and leaves, eyes tilted down at the sides, slow breathing), **Sleep** (closed eyes, settled body, lowered leaves, slow deep breaths), **Hatch** (surprise → joy → three hops → settle). One-shot actions start and end at the rest pose, loops close on themselves, so blending between them in the game is smooth.

The build checks every action: on every 2nd frame no paw triangle may cut a leaf triangle outside the body (`mutantkit.part_overlaps`, BVH on the posed mesh); leaves of the lowest ring that would cross a leg's walking room are moved/opened a few degrees at build time (`hits_legs`).

Roblox limits: bones cannot scale. Blinks, squints and wide eyes are keyed as eye-bone **scale** in Blender (they show in the previews and in Blender), but in Roblox they must be done by the game (the existing `SproutRig` scales eye parts by size); everything else is bone rotation/translation and imports as is.

### Baby Slime remaster (hybrid)
The slime is translucent jelly with glowing insides, which Roblox draws with part Transparency and Neon, not with Blender shaders. So the model is **geometry only**: 15 separate meshes, named after the `SlimeRig` roles (`Body`, `Eye_L/R`, `Iris_L/R`, `Shine_L/R`, `HappyArc_L/R`, `Brow_L/R`, `Dna`, `DnaRungs`, `CoreGlow`, `Bubbles`), no textures; in Roblox each MeshPart gets its Color/Material/Transparency from `CreatureConfig` as today. About 9.8k triangles in all (body 4.7k), 15 parts instead of 40. The shapes come from the game itself (`reference.json`): the body is `CreatureMesh` ported to Python at a finer grid (40×60 instead of 30×44) with soft lumps on the back only (the face keeps the exact surface the brows slide on), softer horns (one slightly shorter and more tilted), eyes set 0.035 deeper, arched tapered brows and one-piece "^" arcs lying on the surface, a continuous double helix with beads instead of balls and sticks. Blender materials (transmission jelly, emissive DNA, transparent glow) are for the renders only.

`--poses` applies the real `SlimeRig` output (every part's placement and size per emotion, through a jump, mid-blink) to the new meshes and renders it: the existing animations work on the new geometry without changes to the rig.

### Colour mutations
The painter takes its colours from the `C` palette dictionary at the top of `build.py`. A mutation recolour is the same script with another palette (or a hue shift of the albedo) → another texture; the mesh and rig are shared.

### Budgets (Roblox)
≤ 12k triangles per textured mutant, 1 material, 1 texture (Roblox shows at most 1024², the 2048 bake is downscaled on upload), ≤ 20 bones, 1 stud = 1 Blender unit, pivot at the ground between the paws, the face looks along −Y in Blender (−Z / LookVector in Roblox).

## Importing into Roblox Studio (needs you, once per model)

Nothing below has been tried in Studio yet (it is not available in the cloud session). The game keeps the old models until the new ones are approved and imported; loading the `.rbxm` templates is the next step, not part of this one.

### Sproutling
1. Studio → **Avatar** tab (or Home) → **Import 3D** → `assets/mutants/Sproutling/Sproutling.fbx`.
2. In the import window: keep **Rig** (skinned), check that the preview shows the orange texture; if the size is wrong, set *File Dimensions → Scale Unit* to **Stud** (the model is 2.9 studs tall).
3. Import: you get a Model with a MeshPart (+ texture) and Bones. Studio uploads the mesh and texture to **your** account — those are the real asset IDs (none are made up here).
4. Check: `Model:GetExtentsSize()` ≈ (2.4, 2.9, 2.2), the face looks along the model's LookVector (−Z). If it looks backwards, rotate the import by 180° in the importer (axis conversion could not be checked without Studio).
5. Right-click the Model → **Save to File…** → `assets/mutants/Sproutling/Sproutling.rbxm` and commit it. The next phase loads this template through Rojo and makes `MutantVisuals` clone it (scaled per size tier) instead of the procedural fallback.
6. Animations (optional, to check them in Studio): select the imported rig → **Avatar → Animation Editor** → ⋯ → **Import → From FBX Animation** → `assets/mutants/Sproutling/animations/Sproutling_Idle.fbx` (and the other 8). Bone names match. Eye scale keys are dropped by Roblox (see Animations). **Publish to Roblox** gives the real Animation ids; none are invented here.

### Baby Slime (new model)
1. **Import 3D** → `assets/mutants/BabySlime/BabySlime.fbx`. It has no rig: 15 MeshParts, no textures. Scale Unit **Stud**; the model is 2.3 studs tall, like the game's slime.
2. Check the part names (Body, Eye_L, Iris_L, … Bubbles) and that the face looks along −Z.
3. **Save to File…** → `assets/mutants/BabySlime/BabySlime.rbxm`, commit. The game still builds the old slime: switching to the template (Role/Side attributes from the names, colours and transparency from `CreatureConfig`, size tiers by scaling the parts) comes after your approval.

## Blender MCP (optional)

[blender-mcp](https://github.com/ahujasid/blender-mcp) is a Blender add-on + a local MCP server that lets Claude drive an open Blender scene and see viewport screenshots. It only works when Claude Code runs on the same computer as Blender (not in a cloud session) and needs `uv` plus the add-on installed. It also executes arbitrary Python inside Blender. The script pipeline above already covers building, rendering and checking, so MCP is a convenience for interactive tweaking, not a requirement. Not installed — ask first.
