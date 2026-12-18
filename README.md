# PixelPlanets

A collection of Godot shaders to generate pixel planets. Try a web version here: https://deep-fold.itch.io/pixel-planet-generator

The web version only exposes some options, to use all options (noise generation, lighting, colors, etc.) you have to use the actual shaders.

Ports to other engines:
 * Monogame port by EnthusiastGuy: https://github.com/EnthusiastGuy/MonoGame-Pixel-Planets
 * Unity port by Hmc: https://github.com/hmcGit/UniPixelPlanet
 * Unity port by Marcus-garvey (based on port by Hmc): https://github.com/marcus-garvey/UniPixelPlanet
 * Defold port by Selimanac: https://github.com/selimanac/defold-pixel-planets
 * Javascript port by Timur310: https://github.com/Timur310/PixelPlanets

## Development notes

* Built with **Godot 4.7** using the **Compatibility** renderer (also required for web export).
* Desktop exports (PNG / GIF / spritesheet) are written to `user://exports`
  (on macOS: `~/Library/Application Support/Godot/app_userdata/PixelPlanets/exports`)
  and the folder is revealed after each export. On web the browser downloads the file.

### The PixelGen dock (in the Godot editor)

Turn it on once: **Project → Project Settings → Plugins → PixelGen → Enable**. A **PixelGen** tab
appears in the right-hand dock, next to Signals and Groups.

1. Pick a **Type** and a **Seed** (**New** gives a random one). With **Palette from seed** on, the seed also picks the colours.
2. The preview animates live. Drag on it to move the light.
3. **Tune in Inspector** shows every setting in the Inspector, including all shader values
   under *Tuning*, with sliders and revert arrows. The preview follows your edits.
4. Choose an **Output** (Arkerion planet sheet 50×3, grid sheet, PNG, GIF), a **Folder**, and a **Name**
   (`{n}`, `{seed}` and `{type}` are filled in), then click **Bake**. **Batch** bakes that many seeds in a row with the same
   settings and skips bad ones.
5. Every bake writes `<file>.pixelgen.tres` next to the image. Double-click it later to load it back into
   the dock, change something, and **Bake** again to replace it.

To use it in another project (e.g. Arkerion), copy `addons/pixelgen` there and enable the plugin.
Add `addons/gdgifexporter` too if you want GIF output.

### Code layout

* `addons/pixelgen/`: the generator core, meant to be copied into games (Arkerion) as-is.
  * `core/`: `PixelGenerator` (the interface), `PixelGenParams` (a preset: everything needed to recreate an asset),
    `PixelGenFrameBaker` (off-screen rendering), `PixelGenRegistry` (lists generators).
  * `planets/`: one generic `PixelGenShaderPlanet` plus one `defs/*.tres` per planet type, with
    `shaders/` and colour `recipes/`. **To add a planet type**, add a def (and a recipe); no new code is needed.
* `GUI/`: the standalone app, which only talks to generators.
* `docs/generator-core-design.md`: design and roadmap.

Using a planet in a game:

```gdscript
var gen := PixelGenRegistry.find(&"planet.lava_world")
var params := gen.make_params(12345)      # or load("res://my_planet.tres")
params.size_px = 100
# Optional: the palette from the seed too, so one number gives the whole planet.
params.colors = gen.random_colors(PixelGenSeedStream.new(12345).derive("palette"))
var node := gen.create_node(params)       # animates by itself
node.position = gen.frame_origin(params)
add_child(node)
```

### Batch export

`tools/batch_export.gd` makes many assets at once from consecutive seeds, each with its own
palette and a `.pixelgen.tres` preset to re-bake it later. Seeds that come out badly (e.g. tiny
asteroids) are skipped. For example, 10 Arkerion planet sheets (50×3 frames) named `planet_21` to `planet_30`:

```bash
Godot --path . --script res://tools/batch_export.gd -- --types=planet.lava_world,planet.ice_world,planet.gas_giant_2 --seed=1000 --count=10 --out=res://exports/galaxy_a --name=planet_{n} --index=21 --layout=arkerion
```

Re-bake a folder after changing a shader or a preset:

```bash
Godot --path . --script res://tools/batch_export.gd -- --rebake=res://exports/galaxy_a
```

All options are listed at the top of the script. Every export from the app also writes a preset next to the file.

### Regression check

`tools/render_planets.gd` renders every planet type at fixed seeds and compares the
result pixel-for-pixel with `tools/reference/`, once with PixelPlanets seeding (format 0) and once with seed streams (format 1, `_f1` files). Run it after upgrading Godot or editing a shader
(it needs a real renderer, so don't pass `--headless`):

```bash
Godot --path . --script res://tools/render_planets.gd -- --out=/tmp/pp_render --compare=$PWD/tools/reference
```

It exits with code 1 and prints `DIFF` lines if anything changed.

The dock has its own self-test, run inside the real editor (the plugin must be enabled). It bakes into
`res://exports/_pixelgen_selftest`, checks the results, removes them and closes the editor:

```bash
Godot -e --path . -- --pixelgen-selftest
```

`tools/unit_tests.gd` checks things that need no renderer: the seed stream's exact numbers,
palettes, and saving and loading presets:

```bash
Godot --headless --path . --script res://tools/unit_tests.gd
```

`tools/gui_smoke.gd` drives the real app (every generator, every control, preview against the
references, and exports into `user://test_exports`):

```bash
Godot --path . --script res://tools/gui_smoke.gd -- $PWD/tools/reference
``` If a change is intended,
copy the new PNGs from `--out` into `tools/reference/`.
