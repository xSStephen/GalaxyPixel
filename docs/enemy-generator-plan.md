# Enemy generator: plan

Status: **E1–E3 done (2026-12-18).** See §6–7. E4 (kitbashing) and E5 (procedural small stuff) are optional. Builds on the generator core
(`docs/generator-core-design.md`) and on galaxy styles (§15 there).

## 1. What Arkerion needs (measured in `final-space`)

| Kind | File | Format | Per planet |
| --- | --- | --- | --- |
| Regular enemies | `assets/sprites/enemies/regular_enemy/<name>_regular_enemy.png` | 320×64: **5 designs side by side**, one per roster column. Not animation frames; every roster uses `anim_rows: 1`. | 5 (grunt, spreader, tank, threat, spice) |
| Elite enemies | `assets/sprites/enemies/elite_enemy/<name>_elite_enemy.png` | 512×128: 4 designs of 128 px | 4 |
| Mini-boss | `assets/sprites/enemies/mini_bosses.png` | one 2560×128 atlas, frame = planet; per-frame hitboxes hard-coded in `mini_boss.gd` (`MINI_BOSS_HITBOX_FRAMES`) | 1 |
| Boss (Warden) | `assets/sprites/enemies/boss/1_exodia.png` | 14-frame animated 256 px sheet, a unique story character | out of scope |

Regular enemy hitboxes are derived from the frame size (`enemy.gd`), so new sprites need no hitbox data.
Mini-bosses do. The galaxies plan already lists the 20-frame mini-boss atlas as something to rework.

**The art** (all 100 regular, 80 elite and 20 mini-boss sprites):
- **Hard pixel edges:** no semi-transparent pixels.
- **Dark outline** on 72–94% of edge pixels.
- **Painted shading:** a median of 47 colours per 64 px sprite and 65 per 128 px sprite.
- **Symmetric shapes, one-sided lighting:** 96% (regular) and 98% (elite) of silhouettes mirror
  left-right, but only 30–47% of pixels match their colour, because the shading is lit from one side.
- **One accent colour:** metal greys plus a single saturated accent family for cores, engines and trims.
- **Arkerion already recolours.** Kepler (cyan) and Ember (red/brown) use the same shapes for at
  least three of their five units.

## 2. What was tried

Two throwaway prototypes, run on Kepler's five units:

- **A. Recolour.** Find the sprite's accent hue family (saturated, bright pixels) and rotate the whole
  family to a target hue. Give the metal body a light coat of the same hue. Brightness is untouched,
  so shading and outlines survive.
  **Result: looks like Arkerion's own art.** Teal, orange and violet variants read as new planets'
  enemies, and two-accent designs stay coherent.
- **B. Procedural.** A random symmetric shape (hull, wings, pods, struts), depth shading, a glowing
  core and a dark outline.
  **Result: far below the art.** It's blobby, with no panel detail, readable only as generic drones.
  More work would improve it, but random shapes won't reach painted 64 px ships.

## 3. Recommendation

Build in three parts. The first part is useful on its own.

### E1. Recolour generator (core)

- **`PixelGenSpriteSource`**: a library of base designs read from image files, e.g. Arkerion's
  regular, elite and mini-boss sheets, cut into frames. Each design remembers its sheet, its column,
  and its role (from the column for regular enemies) or kind.
- **`PixelGenRecolor`**: a CPU image generator, `PixelGenerator` subclass (`category = &"enemy"`).
  Its params are the source design, the accent hue, the body tint, an accent saturation and
  brightness, and, for two-accent designs, whether the second accent family follows the first or
  gets its own hue. Deterministic, with no randomness of its own.
- **Uses the existing machinery:** the same `PixelGenParams`, presets, `FrameBaker` (one frame) and
  exporters, so recoloured sprites get `.pixelgen.tres` presets like planets do.
- **Mini-bosses:** the output also gives the source's hitbox rectangle, since the shape is unchanged.

### E2. Rosters and galaxies

- **A planet's enemy roster** is 5 regular designs (one per role), 4 elites and 1 mini-boss. They're
  picked from the library by seed, kept per role so sizes and hitboxes stay sensible, and
  recoloured with the planet's accent hue.
- **Galaxy integration:** the GALAXY export can also write each planet's
  `<name>_regular_enemy.png` (320×64), `<name>_elite_enemy.png` (512×128) and mini-boss (128×128).
  Accent hues come from the galaxy colour plus the planet's hue jitter, so a planet and its enemies
  match.
- **Variety:** within a galaxy, designs aren't reused until the library runs out. There are 100
  regular designs, against 50 needed for 10 planets × 5 roles, so one galaxy needs no repeats.

### E3. In the app

- **An ENEMIES tab.** Pick a planet (or "current planet") and it shows the roster on the left: 5
  regulars and 4 elites, plus the mini-boss. Click a design to swap it (next design for that role),
  and adjust the accent hue and tint. Export writes the Arkerion sheets.
- **Settings:** the library folder (e.g. `final-space/assets/sprites/enemies`), remembered like the
  export folder.

### Later, only if wanted

- **E4. Kitbashing:** new shapes from parts of existing designs (hulls, wings, cores) cut out once
  and recombined by seed. This needs a one-off part-cutting step, and it's uncertain whether the
  seams hold up at 64 px. Worth a 1-day spike before committing to it.
- **E5. Procedural small stuff:** debris, bullets, pickups and far-background traffic, where
  prototype B's quality is enough.

## 4. Things to decide

1. **Approach:** recolour first (E1–E3), as recommended? Or spike kitbashing first?
2. **Where the source art lives:** read it from Arkerion's folder (recommended), or copy it into this
   repo? This repo carries Deep-Fold's MIT license, and Arkerion's art isn't MIT. So the generator
   should read it from a folder you choose, and neither the art nor recoloured versions of it should
   be committed here.
3. **Scope:** regular, elite and mini-boss (recommended), with Wardens left hand-made?
4. **Mini-bosses:** write one 128 px PNG plus its hitbox per planet, or extend the
   `mini_bosses.png` atlas? Arkerion's `mini_boss.gd` needs a change for planets past 20 either way.
5. **Repeats across galaxies:** with 100 regular designs, three galaxies of 10 planets need 150
   slots, so some designs will reappear in another colour, as Kepler/Ember already do. Is that
   acceptable, or should new base designs come first?

## 5. Estimate

| Part | Work | Visible result |
| --- | --- | --- |
| E1 | recolour generator, source library, presets, tests | recoloured sheets from the command line |
| E2 | rosters, galaxy export of enemies | a galaxy exports planets + matching enemies in Arkerion formats |
| E3 | ENEMIES tab in the app | browse, swap and recolour rosters in the app |

Each part ends with tests. Like the planets, recolouring is pixel-exact and deterministic, so
reference images work for it too. To avoid committing Arkerion art, the reference images would be
made from a small test sprite drawn for the purpose.

## 6. E1: what was built

- **`addons/pixelgen/enemies/sprite_library.gd`** (`PixelGenSpriteLibrary`) scans a folder laid out
  like Arkerion's. It cuts each sheet into designs with ids like `regular/kepler/2` (role from the
  column), `elite/ember/0` or `mini_boss/7`, skips empty frames, and measures each design's accent
  hue. On Arkerion's folder it finds all 200 designs: 100 regular, 80 elite, 20 mini-boss.
- **`addons/pixelgen/enemies/recolor_generator.gd`** (`PixelGenRecolor`, id `enemy.recolor`) holds:
  - the params `source`, `hue_shift`, `accent_saturation`, `accent_brightness`, `body_tint` and
    `body_hue_offset`, kept in `PixelGenParams.overrides` and shown as Tuning in the Inspector
  - `params_for(design, target_hue, body_tint)`, which aims a design at an absolute hue (the way
    galaxies will use it)
  - rendering on the CPU. Untouched pixels keep their exact value, so neutral settings give an
    identical copy.
- **Core changes:**
  - `PixelGenerator.render_image()` lets CPU generators skip the viewport in `PixelGenFrameBaker`.
  - `PixelGenRegistry.register()` / `of_category()` add generators that need setting up first.
- **Tools:** `tools/recolor_enemies.gd` (list, whole sheets in Arkerion's layout, single designs
  with presets), and `batch_export.gd --library=` for re-baking enemy presets.
- **Tests:** original fixture sprites in `tools/fixtures/enemies/`, made by
  `make_enemy_fixtures.py` in the same layout, plus 9 pixel-exact reference sheets in
  `tools/reference/enemies/`. The unit tests check that neutral settings give a copy, that
  accents land on the target hue, that only accent pixels change without body tint, that alpha
  never changes, that presets round-trip, and the references.

Checked on Arkerion's real art (output kept outside both repos):
- Kepler's regulars recoloured to teal, Ember's elites to blue and all 20 mini-bosses to violet
  all keep their detail.
- A re-baked preset is pixel-identical.
- **Two things to know:**
  - A design whose metal is itself strongly coloured counts that metal as accent, so the whole
    sprite changes colour. Ember's rust-red fourth elite turns fully blue, which reads as a
    deliberate variant.
  - Designs already close to the target hue barely change.

## 7. E2 + E3: rosters, galaxies, the ENEMY tab

- **`enemies/enemy_roster.gd`** (`PixelGenEnemyRoster`) holds:
  - the designs: 5 regulars (role order), 4 elites and a mini-boss
  - the colours: `recolor`, `hue`, `body_tint`, `unify`, `saturation`, `brightness`
  - `pick(library, seed, used)`: by seed, per role, avoiding designs in `used` while the pool has
    others
  - `swap()`: next or previous design of the same pool
  - `sheets()` (Arkerion's sizes) and `export()`, which writes `<name>_regular_enemy.png`,
    `<name>_elite_enemy.png`, `<name>_mini_boss.png` and `<name>.roster.tres`
- **Galaxies:** `PixelGenGalaxyStyle.enemy_rosters(library, count)` gives one roster per planet.
  There are no repeats within a galaxy while the library has fresh designs, and colours follow the
  galaxy colour with per-planet jitter. New style fields are `enemy_tint` (0.15) and `enemy_unify`
  (0.7); a style with tint 0 (Natural) leaves enemy colours alone. `batch_galaxy(..., library)` and
  `batch_export.gd --galaxy ... --library=` also write enemies.
- **App:**
  - The ENEMY tab has the folder (remembered), roster seed, a 10-cell grid (click to swap,
    right-click back), recolour, hue, tint, unify, saturation and brightness, MATCH PLANET COLOUR,
    EXPORT ENEMIES, and save/load roster.
  - The GALAXY tab has an ENEMIES TOO switch, and opening a galaxy planet shows its roster.
  - Recolouring 10 designs on the CPU takes a moment, so slider changes are batched for 0.12 s.

Findings:
- **Moving all accents by the same amount isn't enough for galaxies.** Many Arkerion designs use
  two or three accent colours, and after the shift most of them still landed on unrelated hues:
  Galaxy C's enemies came out purple, green and pink, not orange. **`accent_unify`** (new param)
  pulls each accent towards the target by that fraction of its distance. Galaxy rosters use 0.7,
  which made Galaxy C read as one orange-red-gold family. At 0 the old behaviour is kept
  pixel-for-pixel, so the E1 references are unchanged.
- **Mini-boss hitboxes** aren't written yet. Arkerion's `mini_boss.gd` has them hand-set per atlas
  frame, and it needs a change for planets past 20 anyway.
