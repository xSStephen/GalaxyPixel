# PixelPlanets

A pixel-art planet generator for macOS, built with Godot 4.7. It's based on
[PixelPlanets by Deep-Fold](https://github.com/Deep-Fold/PixelPlanets) (MIT) and reworked into a generator core
(`addons/pixelgen`) for making assets for Arkerion.

## Using the app

Open **`builds/PixelPlanets.app`**: double-click it, or drag it into Applications. (To make or update it,
see [Building the app](#building-the-app).)

Drag on the planet to move the light. On the right:

- **PLANET**
  - **Type**, **Seed** (RAND for a random one), **Pixels**, **Rotation** and **Dither**.
  - **Colors**: click a swatch to edit it, or use RANDOM / RESET. **FROM SEED** gives every seed its own
    palette. **IMPORT / EXPORT** copies the colours as hex codes.
  - **Layers**: switch clouds, rings and so on off and on.
- **TUNE**: a slider for every shader value of the current planet type (land cutoff, octaves, cloud cover, …).
  RESET ALL goes back to the defaults. Tuning is saved in presets.
- **EXPORT**
  - **Output**:
    - *Arkerion sheet*: 50×3 frames, exactly what Arkerion loads as `planet_<id>.png`.
    - *Sprite sheet*: any grid, with an optional gap between frames.
    - *PNG*: the first frame.
    - *GIF*: a looping animation.
  - **Folder**: CHOOSE opens the macOS folder picker, and the app remembers it. You can point it straight
    at `final-space/assets/sprites/planets`. OPEN shows the folder in Finder.
  - **Name**: a pattern with `{n}` (the number next to it), `{seed}` and `{type}`, e.g. `planet_{n}`.
  - **EXPORT** writes the file plus `<file>.pixelgen.tres`, a preset that can recreate it exactly.
  - **EXPORT BATCH** exports that many planets from the next seeds with the same settings, and skips bad
    seeds such as tiny asteroids.
  - **SAVE / LOAD preset** stores or restores the type, seed, colours, tuning and output settings.

- **GALAXY**: a whole galaxy from one seed. While this tab is open, the left side shows its planets in a grid,
  numbered from the EXPORT tab's N (e.g. 21–30). Click a planet to open it in PLANET.
  - **Style**: what the galaxy is made of.
    - *Galaxy A: Debris*: rocky worlds and asteroids, in blue.
    - *Galaxy B: Storms*: gas giants and cloudy worlds, in teal.
    - *Galaxy C: Surface*: dry, lava and ice worlds, in orange.
    - *Natural*: every type, in its own colours.
  - **Galaxy seed** (RAND for a new galaxy) and how many **Planets**.
  - **Colour**: the galaxy's colour, like the `color` in Arkerion's galaxy files.
  - **Tint**: how strongly palettes take that colour (0 = own colours, 1 = fully).
  - **Hue spread**: how much individual planets may differ. **Saturation** and **Brightness** adjust the
    whole galaxy.
  - **Planet types**: how often each type appears (0 = never).
  - **EXPORT GALAXY** writes every planet, using the EXPORT tab's output, folder and name, plus a
    `<style>.galaxy.tres` file. **SAVE / LOAD** keeps your own styles.

  The same style and seed always give the same galaxy. With **ENEMIES TOO** on (and an enemy folder chosen in
  ENEMY), each planet's enemies are exported as well, in the galaxy's colours.
- **ENEMY**: a planet's enemies, recoloured from hand-made designs. While this tab is open, the left side shows
  the roster: 5 regulars (grunt, spreader, tank, threat, spice), 4 elites and a mini-boss.
  - **Enemy folder**: by default the app uses its **built-in** copy of Arkerion's enemies (`enemy_library/`, see
    below). CHOOSE points it at another folder laid out like Arkerion's `assets/sprites/enemies`; BUILT-IN switches back.
  - **Roster seed** (RAND for a new set). Click a design on the left to swap it for the next one of that kind;
    right-click goes back.
  - **Recolour**, **Hue**, **Metal tint**, **Unify** (pulls multi-coloured designs onto the hue),
    **Saturation**, **Brightness**. **MATCH PLANET COLOUR** takes the hue from the current planet.
  - **EXPORT ENEMIES** writes `<name>_regular_enemy.png` (5 × 64 px), `<name>_elite_enemy.png` (4 × 128 px),
    `<name>_mini_boss.png` and a `.roster.tres`, using the EXPORT tab's folder and name.
  - Opening a planet from the GALAXY grid also shows its enemies here.

Sprite sheets loop seamlessly: frame *i* is at loop time *i / frames*.

### The built-in enemy library

`enemy_library/` is a copy of Arkerion's `assets/sprites/enemies` (PNG files only). The app uses it by default,
and building the app packs it in. It is **git-ignored**, because the GitHub repo is public and the art belongs to
Arkerion. So it exists only on this Mac. To refresh it after the enemies change in Arkerion:

```bash
rsync -a --delete --include='*/' --include='*.png' --exclude='*' /Users/stefan/Developer/game_dev/final-space/assets/sprites/enemies/ enemy_library/
```

Then open the project in Godot once (or run an import) and rebuild the app.

## Building the app

You need Godot 4.7.1 and its export templates (Editor → Manage Export Templates). From the project folder:

```bash
/path/to/Godot.app/Contents/MacOS/Godot --headless --path . --export-release "macOS" "$PWD/builds/PixelPlanets.app"
```

The preset (`export_presets.cfg`) makes a universal build (Apple Silicon and Intel), ad-hoc signed so it
runs on your own Mac. Tests, docs and the editor panel are left out. To check a build without its
window:

```bash
builds/PixelPlanets.app/Contents/MacOS/PixelPlanets -- --selftest
```

To work on the app itself, open the project in Godot and press **F5**. The app's code is in `app/`.

## Making many planets from the command line

`tools/batch_export.gd` does the same as EXPORT BATCH, but can mix planet types. This makes 10 Arkerion
sheets named `planet_21` … `planet_30`:

```bash
Godot --path . --script res://tools/batch_export.gd -- --types=planet.lava_world,planet.ice_world,planet.gas_giant_2 --seed=1000 --count=10 --out=/abs/folder --name=planet_{n} --index=21 --layout=arkerion
```

Or a whole galaxy, from a built-in style name or a `.galaxy.tres` file:

```bash
Godot --path . --script res://tools/batch_export.gd -- --galaxy="Galaxy B: Storms" --count=10 --out=/abs/folder --name=planet_{n} --index=31
```

Add `--library=/abs/final-space/assets/sprites/enemies` to write each planet's enemies too.

Re-bake every `*.pixelgen.tres` in a folder (e.g. after changing a shader):

```bash
Godot --path . --script res://tools/batch_export.gd -- --rebake=/abs/folder
```

All options are listed at the top of the script.

## Recolouring enemies (command line)

`tools/recolor_enemies.gd` makes new enemies from hand-made ones by moving their accent colours (cores,
engines, trims) to a new hue, keeping shapes, shading and outlines. It reads any folder laid out like
Arkerion's `assets/sprites/enemies`, so that art stays in its own project. It runs headless.

```bash
Godot --headless --path . --script res://tools/recolor_enemies.gd -- --library=/abs/final-space/assets/sprites/enemies --list
```

```bash
Godot --headless --path . --script res://tools/recolor_enemies.gd -- --library=/abs/final-space/assets/sprites/enemies --sheet=regular/kepler --hue=0.42 --tint=0.15 --out=/abs/folder --name=newplanet
```

- `--sheet=regular/<name>` writes `<name>_regular_enemy.png`, `elite/<name>` writes `<name>_elite_enemy.png`,
  and `mini_boss` writes `mini_bosses.png`, all in the original layout.
- `--design=<id>` writes one design plus a `.pixelgen.tres` preset.
- `--hue` puts the accents on a hue (0–1). `--hue-shift` moves them relative to their own colour instead.
  `--tint` colours the metal too.

Re-baking a folder of enemy presets needs the same folder: `batch_export.gd --rebake=<folder> --library=<enemies folder>`.
See `docs/enemy-generator-plan.md` for what's next (rosters, galaxies, an ENEMIES tab).

## Code layout

- `app/`: the PixelPlanets app (`App.tscn` and `app.gd`). It only talks to generators.
- `GUI/`: the app's theme, font images and star particles.
- `addons/pixelgen/`: the generator core, which can be copied into other Godot projects as-is.
  - `core/`: `PixelGenerator` (the interface), `PixelGenParams` (everything needed to recreate an asset),
    `PixelGenSeedStream` (deterministic seeds), `PixelGenFrameBaker` (off-screen rendering),
    `PixelGenRegistry` (lists generators), and `export/` (sheets, GIF, presets, batch).
  - `planets/`: one generic `PixelGenShaderPlanet`, plus a `defs/*.tres` file per planet type, with its
    `shaders/` and colour `recipes/`. **Adding a planet type** means adding a def and a recipe; no new code.
  - `enemies/`: `PixelGenSpriteLibrary` (base designs read from a folder), `PixelGenRecolor`
    (a CPU generator that recolours them exactly) and `PixelGenEnemyRoster` (a planet's enemies).
  - `galaxy/`: `PixelGenGalaxyStyle` (planet types and colour theme) and the built-in `styles/`.
  - `editor/`: an optional PixelGen panel for the Godot editor. It's off; turn it on under
    Project → Project Settings → Plugins.
- `tools/`: the batch tool and the tests.
- `docs/generator-core-design.md`: design, roadmap and notes for each phase.

Using a planet directly in a game:

```gdscript
var gen := PixelGenRegistry.find(&"planet.lava_world")
var params := gen.make_params(12345)      # or load a saved preset's .params
params.colors = gen.random_colors(PixelGenSeedStream.new(12345).derive("palette"))  # optional
var node := gen.create_node(params)       # animates by itself
node.position = gen.frame_origin(params)
add_child(node)
```

## Tests

Run these from the project folder. All except the unit tests need a real renderer, so don't pass
`--headless`. Each exits with code 0 when everything passes.

```bash
Godot --headless --path . --script res://tools/unit_tests.gd
```

```bash
Godot --path . --script res://tools/render_planets.gd -- --out=/tmp/pp_render --compare=$PWD/tools/reference
```

```bash
Godot --path . --script res://tools/app_smoke.gd -- $PWD/tools/reference
```

- **unit_tests**: the seed stream's exact numbers, palettes, presets, sheet layouts, the built-in
  galaxies' planets, and enemy recolouring against `tools/reference/enemies/`. Those references are made
  from original test sprites in `tools/fixtures/` (`make_enemy_fixtures.py`), never from Arkerion's art. After an intended
  change, rewrite them with `-- --write-enemy-references`.
- **render_planets**: renders every planet type at fixed seeds and compares them pixel for pixel with
  `tools/reference/`, in both seeding formats. Run it after upgrading Godot or editing a shader. If a
  change is intended, copy the new PNGs from `--out` into `tools/reference/`.
- **app_smoke**: drives the app through every planet type and control. It checks the preview against the
  references, every export type, re-bake, presets, batch, the GALAXY tab and the ENEMY tab (on the fixture
  sprites), and uses its own settings and export folder.

## Credits

The planet shaders and the original app are by **Deep-Fold** (MIT, see `LICENSE`). Ports of the original:
[MonoGame](https://github.com/EnthusiastGuy/MonoGame-Pixel-Planets),
[Unity](https://github.com/hmcGit/UniPixelPlanet),
[Unity (Marcus-garvey)](https://github.com/marcus-garvey/UniPixelPlanet),
[Defold](https://github.com/selimanac/defold-pixel-planets),
[JavaScript](https://github.com/Timur310/PixelPlanets).
