# Generator core: design

Status: **phases 1–5 and galaxy styles done (2026-12-18); enemies next.** See §10–15 for where the code differs from this plan.

This document describes how to turn PixelPlanets (12 planet types, each with its own script
and a GUI built around them) into a **generator core**. The core should make Arkerion's
planet and enemy art quickly and reproducibly, and leave room for new kinds of generators.

---

## 1. Goals

1. **Arkerion assets, fast.** The galaxies plan (`final-space/docs/galaxies_plan.md`) adds
   30 planets in 3 galaxies, each with its own enemies. The generator should produce them in
   exactly the formats Arkerion already loads (see §2).
2. **Reproducible.** The same generator, preset and seed give the same pixels on any machine
   and any Godot version. `tools/render_planets.gd` checks this.
3. **One core, two front ends.** An editor dock inside Arkerion (the main workflow) and the
   standalone app (desktop and web, for sharing). Neither contains generation logic.
4. **Adding a planet type means adding data**, a `.tres` file plus a shader, not a new
   script and GUI code.

Not goals for now:
- Generating art while Arkerion runs on phones. Arkerion ships baked sheets, but the core
  keeps runtime generation possible (§4.2).
- Matching hand-made enemy art with zero hand-made input (§7).

## 2. What Arkerion needs (observed in `final-space`, Godot 4.7, Mobile renderer)

| Asset | File | Format |
| --- | --- | --- |
| Planet | `assets/sprites/planets/planet_<id>.png` | 5000×300 = 50×3 frames of 100 px. This is PixelPlanets' default sprite sheet export. Loaded by `AnimatedPlanetSprite`. |
| Regular enemy | `assets/sprites/enemies/regular_enemy/<name>_regular_enemy.png` | 64 px frames, 5 per row (e.g. 320×64), rows given by `anim_rows` in the roster |
| Elite enemy | `assets/sprites/enemies/elite_enemy/<name>_elite_enemy.png` | per-planet sheet |
| Mini-bosses | `assets/sprites/enemies/mini_bosses.png` | 20×128 px atlas, one per planet |
| Boss | `assets/sprites/enemies/boss.png` | 128 px |

The project-wide texture filter is nearest. Names come from `PlanetData.get_planet_name(id)`.

## 3. Layout

```
addons/pixelgen/                 ← the only folder Arkerion copies or submodules (name: open question)
  plugin.cfg, plugin.gd          editor plugin entry (editor only)
  core/                          no UI; used by the editor, the app and tests
    pixel_generator.gd           PixelGenerator base class
    generator_params.gd          GeneratorParams resource
    seed_stream.gd               deterministic random numbers
    palette.gd                   Palette resource + colour recipes
    frame_baker.gd               off-screen rendering to Images
    export/                      png, sheet, gif, sprite_frames, sidecar
  planets/
    shader_planet_generator.gd   one generic generator for all shader planets
    shaders/*.gdshader           today's shaders, moved
    defs/*.tres                  one PlanetDef per planet type
    recipes/*.gd                 colour recipes (today's randomize_colors)
  enemies/                       later (§7)
  editor/                        dock UI
app/                             standalone GUI (today's GUI/, rebuilt on the core)
tools/                           render_planets.gd regression test + reference images
```

Rules: `core/` never references `editor/` or `app/`. Front ends never set shader uniforms
themselves; they go through a generator.

## 4. Core concepts

### 4.1 `GeneratorParams`: everything needed to recreate an asset

```gdscript
class_name GeneratorParams extends Resource
@export var generator_id: StringName        # &"planet.terran_wet"
@export var seed: int
@export var size_px: int = 100
@export var palette: Palette
@export var light := Vector2(0.39, 0.39)
@export var rotation := 0.0
@export var dither := true
@export var overrides: Dictionary = {}      # only the values the user changed: "Land/river_cutoff": 0.41
@export var format_version := 1             # bump when output for the same inputs changes on purpose
```

Saved as a `.tres` preset. In Arkerion, `planet_21.tres` becomes the **source** of planet 21's
art: re-bake it at 128 px later, tweak one value, or rebuild after a shader fix, with no
hand-editing of PNGs.

### 4.2 `PixelGenerator`: the interface every generator implements

```gdscript
class_name PixelGenerator extends RefCounted
func get_id() -> StringName
func get_display_name() -> String
func get_category() -> StringName                    # &"planet", &"star", &"enemy", ...
func describe_params(p: GeneratorParams) -> Array[Dictionary]   # property-list style dicts (name, type, hint, hint_string)
func make_params(seed: int) -> GeneratorParams       # defaults + seeded rolls (cloud cover, palette, ...)
func frame_size(p: GeneratorParams) -> Vector2i      # canvas incl. rings/flares
func create_node(p: GeneratorParams) -> CanvasItem   # live node: GUI preview, or in-game use
func apply(node: CanvasItem, p: GeneratorParams)     # push params into an existing node (cheap; used while dragging sliders)
func set_loop_time(node: CanvasItem, t: float)       # t in [0, 1): frame 0 and frame N line up exactly
```

There are two families behind the same interface:
- **Shader generators** (planets, stars, galaxies, black holes) run on the GPU. The node is a
  `Node2D` with one `ColorRect` per layer, the same as today. Because the node is an ordinary
  scene, it could run inside Arkerion at runtime if that's ever wanted.
- **Image generators** (enemies, §7) run on the CPU and build an `Image` directly. Their node
  is a `Sprite2D`.

Both are exported through `FrameBaker` (§4.5), so every exporter works for every generator.

### 4.3 `PlanetDef`: planets as data

The 12 scripts all do the same thing per layer: set pixels, light, seed, rotation, time,
dither and colours. They differ only in these places:

| Difference | Where today | Field |
| --- | --- | --- |
| Layer drawn bigger than the planet and offset | Ring/Disk ×3 (GasPlanetLayers, BlackHole), Blobs/Flares ×2 (Star) | `PlanetLayer.scale` |
| Rotation offset | Ring, Disk `+0.7` | `rotation_offset` |
| Ignores light | BlackHole, Galaxy, Star | `uses_light` |
| Live animation speed (`0.02`, `0.01`, `0.005`, `0.004`…) | every layer | `live_time_scale` |
| How loop time is computed: `round(size)*2/time_speed` (most), `314.15*time_speed*0.5` (Ring, Disk), `2π*time_speed` (Galaxy), `1/time_speed` (Star body), drives `rotation` instead of `time` (Asteroid) | `set_custom_time` | `loop_mode` enum |
| Random value rolled per seed, e.g. `cloud_cover ∈ [0.35, 0.6]` | Rivers, Islands, GasPlanet | `seeded_ranges` |
| Palette split across layers; one palette feeding two layers; second uniform `dark_colors` | all; GasPlanetLayers | `color_bindings` |
| Colours come from gradient textures, not colour arrays | Star | `ColorBinding.kind = GRADIENT` |
| Colour randomiser | each `randomize_colors()` | `palette_recipe` (script) |

```gdscript
class_name PlanetLayer extends Resource
enum LoopMode { SIZE_OVER_SPEED, CONSTANT_TIMES_SPEED, TAU_TIMES_SPEED, ONE_OVER_SPEED, ROTATION }
@export var name: String
@export var material: ShaderMaterial          # defaults copied from today's .tscn
@export var scale := 1.0
@export var rotation_offset := 0.0
@export var uses_light := true
@export var live_time_scale := 0.02
@export var loop_mode := LoopMode.SIZE_OVER_SPEED
@export var loop_time_scale := 1.0
@export var seeded_ranges: Dictionary = {}    # "cloud_cover": Vector2(0.35, 0.6)

class_name PlanetDef extends Resource
@export var id: StringName
@export var display_name: String
@export var layers: Array[PlanetLayer]
@export var canvas_scale := 1.0               # today's relative_scale
@export var color_bindings: Array[ColorBinding]
@export var palette_recipe: Script
```

A single `ShaderPlanetGenerator` reads any `PlanetDef`. The result is 12 scripts → 12 `.tres`
files and about 6 small recipe scripts (several recipes are near-duplicates).

**Every shader uniform becomes editable for free.** `Shader.get_shader_uniform_list()`
returns each uniform with its `hint_range`, so `describe_params()` can list all of them
(octaves, cutoffs, light borders, noise size...). Today's GUI shows only a few, and the
README says the full set needs editing the shaders by hand. Checked in 4.7.1: for
`LandRivers.gdshader` this returns all 14 uniforms with type and range.

The generator itself sets `pixels`, `seed`, `time`, `light_origin`, `rotation`,
`should_dither` and the colour uniforms, so the generated controls hide them. Their shader
hints aren't reliable anyway: `pixels` says `10..100`, but the app allows 12–5000.

### 4.4 Seeding

Problems today:
- `sd % 1000 / 100.0` gives only **1,000 distinct noise patterns**. Seeds that are a
  multiple of 1000 produce a shader seed of 0, which makes the noise flat.
- All randomness goes through Godot's global generator (`seed()`, `randf()`), so a result
  depends on everything that ran before it.

Proposal: a `SeedStream` that derives child seeds by key:

```gdscript
var s := SeedStream.new(params.seed)
var shader_seed := s.derive("shader:Land").range_f(1.0, 10.0)   # matches the uniform's hint_range(1, 10)
var cover := s.derive("Cloud/cloud_cover").range_f(0.35, 0.6)
var palette := recipe.make(s.derive("palette"))
```

- A child seed is a hash of (seed, key). Adding a new random value later never shifts the
  ones that already exist, so presets stay stable.
- This gives about a million shader seeds instead of 1,000. **Must check in phase 2**: the
  noise is `fract(sin(dot(...)) * 15.5453 * seed)`, and seeds with more decimals could
  show float-precision artifacts on some GPUs. If they do, quantise to steps of 0.001.
- `format_version = 0` keeps the old formula, so phase 1 can match today's output exactly.

### 4.5 `FrameBaker`

`FrameBaker` renders off-screen using one `SubViewport` (transparent background, waits for
`RenderingServer.frame_post_draw`). It's the same approach `render_planets.gd` already uses, and
it works both in the editor (`@tool`) and in the app.

```gdscript
signal progress(done: int, total: int)
func bake(gen: PixelGenerator, p: GeneratorParams, frames: int) -> Array[Image]   # async, loop t = i / frames
func cancel()
```

PNG, sprite-sheet and GIF exports, and the regression test, all go through this one code
path. So if the test passes, the exports are right.

### 4.6 Exporters

| Exporter | Notes |
| --- | --- |
| PNG | one frame |
| Sprite sheet | columns × rows, margin. Preset **"Arkerion planet"**: 50×3 at 100 px. Preset **"Arkerion enemy"**: 5 per row at 64 px. |
| GIF | bundled gdgifexporter |
| `SpriteFrames` `.tres` | ready for `AnimatedSprite2D` |
| Sidecar preset | the `GeneratorParams` saved next to each export, so any shipped PNG can be regenerated |
| Batch | a list of presets or a range of seeds, with file-name templates such as `planet_{id}.png` and `{name}_regular_enemy.png` |

Output location: `user://exports` in the app, or any `res://` folder when running from the
editor dock.

## 5. Front ends

**Editor dock (main workflow).** Enable the add-on in Arkerion and a "PixelGen" dock appears:
- Generator picker, seed field with a dice button, live preview with the light dragged by mouse.
- Parameters are edited in Godot's **own Inspector**: the dock opens the `GeneratorParams`
  resource with `EditorInterface.inspect_object()`. No custom parameter UI to build or maintain.
- "Bake" with target presets, e.g. *Arkerion planet → `res://assets/sprites/planets/planet_{id}.png`*.
  It saves the sidecar preset too and triggers a reimport.

**Standalone app.** Today's GUI rebuilt on the core. It builds its controls from
`describe_params()` instead of hard-coded nodes, and the `gui_zoom` match goes away.
It exports to desktop and web (the web export already works in principle; Compatibility
renderer is in place).

## 6. Galaxy styles

A `GalaxyStyle` resource ties the art of one galaxy together:
- a palette family (hue range, saturation, contrast)
- which planet types may appear, with weights
- enemy part sets and colour rules (§7)
- a galaxy seed

"Galaxy A, planets 21–30" then becomes one style plus 10 seeds. That yields 10 planet presets
and their enemy sheets, all clearly from the same place, and each one can be tweaked
afterwards.

## 7. Enemies (later; the core is shaped for them now)

Arkerion's enemies are detailed, symmetric 64 px creatures and ships with glowing cores and
5 animation frames; bosses are 128 px. Noise and masks alone won't reach that level. The
realistic plan:

1. **Part-based image generator (main path).** Small hand-drawn part libraries: hulls,
   wings, eyes and cores, tentacles, weapons. Each part has anchor points and is drawn in a
   greyscale ramp. Per seed, the generator picks parts, mirrors them, places them on anchors
   and maps the greys to the galaxy palette. Then it adds an outline and shading pass.
   The 5 frames come from per-part motion: core pulse, wing offsets, tentacle sway.
   Effort goes into drawing parts once; after that, every planet gets its roster
   (regular, elite, mini-boss) from a seed.
2. **Mask-based generator** (classic symmetric random-mask sprites) for cheap variety:
   small fodder, debris, bullets, pickups.
3. **Shared post-process stack**, used by both generators and optionally by planets:
   outline, palette quantise, dither, core glow. Implemented as Image operations or a
   shader pass inside `FrameBaker`.

## 8. Migration plan

Every phase ends with `tools/render_planets.gd` passing.

| Phase | Work | Changes how things look? |
| --- | --- | --- |
| 1 | Create `addons/pixelgen/`. Add `GeneratorParams`, `PixelGenerator`, `FrameBaker` and `ShaderPlanetGenerator`. Convert the 12 planet scenes into `PlanetDef`s. The current GUI calls the core. | **No.** Must match `tools/reference/` pixel-for-pixel (`format_version = 0`). |
| 2 | `SeedStream` seeding (`format_version = 1`) | Yes, on purpose: new reference images |
| 3 | Exporters: `SpriteFrames`, sidecar presets, batch, Arkerion sheet presets | No |
| 4 | Editor dock; try it in a copy of Arkerion on a branch | No |
| 5 | Standalone GUI built from `describe_params()`; web export | No |
| 6 | `GalaxyStyle`, then the first enemy generator (part-based) | New output |

Phases 1–3 are the core. Once phase 4 is done, the 30 galaxy planets can be produced inside
Arkerion.

## 9. Open questions

1. **Add-on name.** `pixelgen` is a placeholder.
2. **How Arkerion gets the add-on:** git submodule, copy on release, or a script that syncs
   the folder. Recommendation: submodule, once this repo has a remote.
3. **Baked or runtime in Arkerion?** Recommendation: baked sheets, matching what's shipped
   today and kind to phone GPUs and battery. Runtime stays possible.
4. **Existing 20 planets:** recreate them as presets (only possible if their seeds and
   colours are known), or leave them as PNGs and use the generator only for new content?
5. **Planet sheet size:** keep 100 px / 150 frames for new galaxies, or go bigger now that
   it's a one-click re-bake?
6. **Enemy parts:** who draws the first part library, and in what style (creatures, ships,
   or both)? This decides the scope of phase 6.

## 10. Phase 1: what was built

- `addons/pixelgen/core/`: `PixelGenParams`, `PixelGenerator`, `PixelGenFrameBaker`,
  `PixelGenPaletteRecipe`, `PixelGenRegistry`.
- `addons/pixelgen/planets/`: `PixelGenPlanetDef`, `PixelGenPlanetLayer`, `PixelGenColorBinding`,
  `PixelGenPlanetNode`, `PixelGenShaderPlanet`; 12 defs in `defs/`, 19 shaders in `shaders/`
  (2 of them pulled out of the old scenes, where they were embedded), and 12 recipes in `recipes/`.
- The old `Planets/` folder (12 scenes, 13 scripts) is gone. The app (`GUI/GUI.gd`) only talks
  to generators.
- `tools/render_planets.gd` renders through `PixelGenFrameBaker`. `tools/gui_smoke.gd` drives
  the real app: every generator, every control, preview against the references, and exports.

Where the code differs from §4:
- **Class names have a `PixelGen` prefix** (except `PixelGenerator`), so they can't clash with
  Arkerion's own classes once the add-on is copied in.
- `seed` → `random_seed`, so it doesn't hide Godot's global `seed()`.
- The palette is a plain `colors: PackedColorArray`. A separate `Palette` resource added nothing
  in phase 2, so palette families move into `GalaxyStyle` (phase 6).
- Light and rotation are opt-in (`custom_light`, `custom_rotation`). Each layer has its own
  default (Terran Wet's land is tilted 0.2 and its clouds 0), so "not set" has to stay
  different from any value.
- `preview_zoom()` lives on the generator until phase 5 removes the app's zoom table.

Findings:
- **Three reference images were wrong.** Each was the first capture of a freshly created
  old-style scene, which came out blank or half-drawn (Terran Wet and Ice World at seed
  1234567, t = 0, and Galaxy). Rendering the old scenes again with that fixed produced exactly
  what the core produces, so those 3 references were replaced. All 48 now match.
- **Two colour bugs went away** with colour bindings:
  - Gas giant 2 showed 12 colour buttons, but only the first 6 did anything; now it shows 6.
  - Star wrote 5 colours into a 4-colour array, so the flare colours were shifted; now each
    layer gets exactly its own colours.

  Default renders are unchanged; only colour editing and randomising behave differently.
- Galaxy's colour recipe makes 6 colours for a 7-colour array (the shader only reads 6).
  `random_colors()` fills the rest from the defaults.

## 11. Phase 2: seeding

- **`PixelGenSeedStream`** (`core/seed_stream.gd`): keyed, deterministic random numbers built
  from 32-bit integer math only. Its output is pinned by `tools/unit_tests.gd` and was
  cross-checked against an independent Python implementation.
- **Format 1** (`PixelGenParams.CURRENT_FORMAT`). New params use it; presets keep whatever
  format they were saved with, and format 0 still renders exactly as before (48 references).
  - Shader seed: `derive("shader_seed")`, 1–100 in 0.01 steps, one value per planet shared
    by all its layers. Some layers expect the same seed: Gas giant 2's ring draws the same
    bands as the planet.
  - Per-seed values: `derive("<Layer>/<uniform>")`, e.g. `Cloud/cloud_cover`.
  - Palettes: recipes take a stream. `gen.random_colors(PixelGenSeedStream.new(seed).derive("palette"))`
    gives the same palette for the same seed. Without a stream (the app's Random button)
    it differs each time.
- `tools/reference/*_f1.png`: 48 format-1 renders, each built entirely from the seed,
  palette included.

How the seed range was chosen (measured, not guessed):
- **Sensitivity:** seeds 1.000, 1.001 and 1.005 give near-identical planets, and about 0.01
  apart is needed for a visibly different one. So format 0's 0.01 steps over 0–10 really did
  allow only about 1,000 looks, and finer steps wouldn't help.
- **Range:** seeds up to 1000 still give well-formed planets. Metal and OpenGL renders stay
  identical up to 500; at 1000 a few pixels start to differ. 1–100 gives about 9,900 looks
  per planet type with plenty of margin for other GPUs. Palettes and per-seed values
  multiply that further.
- **Asteroids:** small and broken-up asteroids are as common with old seeds as with new ones
  (median about 1,350 px either way), so that's the shader, not the seed range. A
  minimum-size rule fits better with batch generation (phase 3).

## 12. Phase 3: exporters and batch

- `core/export/`:
  - `PixelGenSheetLayout`: columns, rows and margin, plus `arkerion_planet()` (50×3, no margin).
  - `PixelGenAsset`: params plus kind (PNG, sheet or GIF), layout, file name and fps. It's saved
    next to each export as `<file>.pixelgen.tres`; this is the sidecar preset from §4.6.
  - `PixelGenExporter`: `render()`, `save()`, `write_sprite_frames()`, `rebake_folder()`, `batch()`.
- **Seed rejection:** `PixelGenerator.accepts(frame)` lets batches skip bad seeds. Planets use
  `PixelGenPlanetDef.min_coverage`, which is set to 0.1 for the Asteroid; 3 of 15 seeds were
  skipped in testing.
- `tools/batch_export.gd`: the command-line batch and re-bake tool. It also works in any
  project that has the add-on.
- **App:** the PNG, GIF and sheet buttons render through the exporter, write a preset next to
  each file, and can be cancelled through the baker.

Findings:
- **How Arkerion reads a sheet** (`AnimatedPlanetSprite` in `menu.gd`): frame size =
  gcd(width, height), frames = columns × rows, fps = frames / 15. So sheets need square
  frames, no margin, and columns and rows with no common factor; 50×5 would be read as
  500 px frames. `check()` enforces this when `arkerion_compatible` is on.
- **Old sheets jumped.** The old sheet code skipped one frame at the start of every row, so
  150-frame sheets jumped 3 times per loop. Arkerion's shipped `planet_1.png` and
  `planet_7.png` show it at the wrap. New sheets use t = i / N and loop seamlessly; the jump
  from the last frame to the first is no bigger than a normal step.
- **PNG export** now takes the loop's first frame (t = 0) rather than whatever the live preview
  showed, so it always matches its preset.
- **Portability:** a fresh project with only `addons/pixelgen` and `addons/gdgifexporter` on the
  **Mobile** renderer (Arkerion's) batch-exported fine. Its SpriteFrames loaded with 150 frames,
  and Arkerion's detection logic read the sheets correctly. Mobile renders differ from
  Compatibility ones by at most 0.002% of pixels, so a re-bake inside Arkerion is
  near-identical but not bit-identical.
- **SpriteFrames** files are written as text, so they work before the sheet has been imported
  (in a batch run, for example).
- **GIF export** needs `addons/gdgifexporter` next to `addons/pixelgen`; without it, GIF export
  returns an error instead of crashing.
- **Random palettes ignore the planet type**, as the old Random button did; a lava world can
  come out blue. Themed palettes are `GalaxyStyle`'s job (phase 6).

## 13. Phase 4: editor dock

- `addons/pixelgen/plugin.cfg` + `editor/plugin.gd`: on Godot 4.6+ the dock is an `EditorDock` added
  with `add_dock()`; older 4.x versions fall back to `add_control_to_dock()`. Opening a
  `*.pixelgen.tres` loads it into the dock (`_handles` / `_edit`).
- `editor/dock.gd` has:
  - type, seed, palette (from seed, shuffle, default) and size
  - a live preview; dragging on it moves the light
  - Tune in Inspector
  - output, folder, name pattern and SpriteFrames
  - Bake and Bake batch, with progress and cancel
- **Inspector tuning:** `PixelGenParams` lists its generator's `describe_params()` as
  `Tuning/<Layer>/<uniform>` properties (`_get_property_list` / `_get` / `_set` / revert). Values
  are stored in `overrides`, and only changed ones are kept.
- **Batches keep the template's settings** (tuning, light, rotation, size) for the same
  generator; only the seed and palette change.
- **`editor/selftest.gd`:** 14 checks in the real editor, run with
  `Godot -e --path . -- --pixelgen-selftest`.

Findings:
- **The editor's low-processor mode** sleeps between frames when its window is in the background,
  so baking ran at about 2 fps (over a minute for a 150-frame sheet). `PixelGenFrameBaker` turns
  it off while baking, which brings a whole self-test run down to about 7 s.
- **Frame 0 of a sheet baked in the editor equals the runtime reference render** pixel for pixel.
  The editor and the batch tool give the same output.
- **Arkerion trial:** done in a separate worktree (`game_dev/final-space-pixelgen`, branch
  `pixelgen-dock`, committed locally and not pushed). The `main` checkout, which has uncommitted
  work, was not touched. All self-test checks pass there with the Mobile renderer and
  Arkerion's 8 other plugins loaded, and there are no class-name clashes.
- **Known quirk:** after the self-test runs in Arkerion, that editor's next start prints two
  "Can't find file … during file reimport" errors for files the test deleted. Its file cache
  still lists them. Normal use never deletes fresh bakes, so this only affects the self-test.
- **Exports:** Arkerion only needs the add-on in the editor. Its export presets can leave
  `addons/pixelgen/*` out, unless planets are later generated in-game.

## 14. Phase 5: the PixelPlanets app

Direction change: the **standalone macOS app** is the main tool. The editor panel from phase 4 is
switched off; its code is kept in `addons/pixelgen/editor/` and can be turned back on under
Project Settings → Plugins.

- **`app/App.tscn` + `app/app.gd` replace `GUI/`.** Only the theme, images and star particles remain
  there. The app keeps the retro look on a 640×400 canvas, shown at 2× in a 1280×800 resizable
  window with whole-number scaling so the pixel font stays crisp. It has three tabs:
  - **PLANET**: type, seed, pixels, rotation, dither, colours (palette from seed, import/export), layers.
  - **TUNE**: sliders built from `describe_params()`.
  - **EXPORT**: Arkerion sheet, sprite sheet, PNG or GIF into a folder picked with the native dialog;
    name pattern, batch, and save/load presets.

  The export folder, output type, name pattern and palette-from-seed are remembered in
  `user://settings.cfg`. The default folder is `~/Pictures/PixelPlanets`.
- **macOS build:** `export_presets.cfg` builds `builds/PixelPlanets.app` (universal, ad-hoc signed,
  164 MB). Apple Silicon builds need `rendering/textures/vram_compression/import_etc2_astc`; our
  textures are lossless, so this doesn't change how anything looks.
- **Checks:**
  - `-- --selftest` runs inside the built app: it finds 12 generators and checks the Arkerion sheet,
    GIF, preset round trip and batch.
  - Frame 0 of the built app's sheet equals the project's own render.
  - `tools/app_smoke.gd` replaces `gui_smoke.gd`. For all 12 types it checks the preview against
    both reference sets, every control, every export type, re-bake, presets and batch.
- **Fixed:** after you switched planet type, the rotation slider kept showing the old value even
  though the new planet wasn't rotated. Both the old app and the first version of the new one did
  this. The slider now resets.
- **Default palette:** new planets open with the planet type's own colours. FROM SEED is off by
  default, because seed palettes ignore the planet type (§12).

## 15. Phase 6a: galaxy styles

- **`addons/pixelgen/galaxy/galaxy_style.gd`** (`PixelGenGalaxyStyle`) holds:
  - `galaxy_seed`
  - `planet_types` (id → weight)
  - colour: `color` (like the `color` in Arkerion's galaxy files), `tint`, `hue_spread`, `saturation`,
    `brightness`, `start_from_type_colors`
  - `value_ranges`, which narrow values a type already varies per seed

  Planet *i* comes from `SeedStream(galaxy_seed).derive("planet/i")`: its type, its seed, its hue
  jitter and its values.
- **Themed palettes:** each palette is first rotated so its average hue lands on the galaxy hue,
  keeping its own light/dark and hue steps. Then each colour is *mixed* with that rotated version by
  `tint`. The first version turned hues part of the way instead, which made orange gas giants in a
  blue galaxy come out green or magenta. Nearly grey palettes get a light coat of the galaxy hue.
- **Built-in styles** (`galaxy/styles/`) follow Arkerion's galaxies plan:
  - A, space with debris: blue `(0.4, 0.7, 1.0)`, the plan's example colour
  - B, atmosphere: teal, with cloud cover 0.28–0.40 (lower = cloudier)
  - C, surface: orange
  - Natural: tint 0
- `PixelGenExporter.galaxy_planets()` works out planets 1..N, re-rolling rejected ones (same type),
  and renders a check frame only for types that check frames. The app's grid and
  `batch_galaxy()` both use it, so the grid shows exactly what gets exported. Exports also save
  `<style>.galaxy.tres`.
- **App:** the GALAXY tab described above. **Tools:** `batch_export.gd --galaxy=...`. The built app's
  self-test covers galaxies.

Findings:
- **Sorting StringNames isn't alphabetical.** Godot sorts them by internal pointer, so the same
  galaxy seed picked different planet types depending on the order in which names had been
  created. The app and a script disagreed. The ids are now sorted as text, and the unit tests pin
  the built-in galaxies' planet types.
- **The HSV round trip isn't exact**, so tint 0 changed colours very slightly. Colours now only go
  through HSV when saturation or brightness actually change.
- **Value ranges have to be limited to layers that already vary the value.** Applying
  `cloud_cover` to every layer with that name emptied the gas giants' base layer.
- **The 4.7 dropdown sizing quirk (§10) also hit the app:** "NATURAL (OWN COLOURS)" widened the
  panel. `fit_to_longest_item` is now off on all app dropdowns.
