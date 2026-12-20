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

## 8. Procedural enemies: spike A0 (2026-12-20)

The direction now is real procedural generation: new shapes from a seed, not picks from the library.
The approach is a procedural parts kit plus a painting pipeline. Recolour stays as an option.

- **`enemies/alien_painter.gd`** (`PixelGenAlienPainter`) keeps per-pixel buffers: material, part,
  height, normal and glow. Parts: `lathe` (a hull, optionally faceted), `ellipse` (domes, cores),
  `plate` (wings and panels with bevelled edges) and `strut` (spikes, prongs). Detail passes:
  grooves, glowing circuit traces, ridges, studs, accent paint. `render()` shades with one light
  from the upper left, snaps to colour ramps (metal 9, accent 6, glow 6, glass 5), adds cast
  shadows, dark seams between parts, a darker rim and a near-black outline. `symmetrize()` makes
  the silhouette mirror exactly.
- **`enemies/alien_plans.gd`** (`PixelGenAlienPlans`) has the grunt body plan:
  - a hull with 6 shapes, round or faceted
  - 6 wing types and 3 engine layouts
  - canopy, core or eye
  - optional armour, prongs, wing spikes, panels, traces and trims
  Every choice has its own seed key. Sizes are given for 64 px and scale with the canvas.
- **`enemies/alien_generator.gd`** (`PixelGenAlien`, id `enemy.procedural`) is the
  `PixelGenerator` wrapper (params `role` and `accent_hue`). It isn't registered yet.
- **`tools/alien_spike.gd`** renders an 8×5 sheet (one accent hue per row), optionally under a
  comparison strip. 40 grunts take about 0.3 s.
- **Unit tests (`_aliens`):** same seed gives the same pixels, hard alpha, mirrored silhouettes,
  grunts fill the frame, at most 64 colours, presets round-trip, and the generator scales to 128 px.
  No reference images yet, while the look is still being tuned.

**Tuning pass (same day):**
- Steeper lighting: flat plates are dark gunmetal, surfaces facing the light get a specular step.
- Darker seams wherever parts meet.
- A broad armour body under the hull in about half the designs (arrowhead, hex, shield, manta),
  with inset panel lines.
- Branching circuit traces at 0/45/90° with bright end nodes, instead of straight lines.
- A second accent colour for small lights in about half the designs.
- More studs, grooves and wing panel outlines. Warm metals are muted.

Result: these read as one coherent ship family with Arkerion's light, outline and glowing traces,
and they're clearly better than prototype B. Still behind the hand-made art in detail density and
contrast. Arkerion's grunts also include creatures (beetles, jellyfish, crystals), which need
organic families. Those, and the other roles, come in A1–A3.

## 9. Procedural enemies: A1, the five regular roles (2026-12-20)

- **One seed is one roster.** `PixelGenAlienPlans.faction(seed)` fixes what the five roles share:
  metal tone, the second accent, preferred hull, body, wings and core, how faceted the hulls are,
  how many circuits, the trim style. A role uses the faction's preference 70% of the time when the
  role allows it. Each role's shape comes from its own stream (`alien/<role>`).
- **Roles** (`ROLE_PLANS`: size ranges, allowed parts and odds per role; all fill the 64 px frame):

  | Role | Shape | Extra parts |
  | --- | --- | --- |
  | grunt | as in the spike | — |
  | spreader | short hull, very wide wings or body | 2–3 emitters per side along the leading edge, muzzles glowing forward |
  | tank | wide hull, always an armour body (hex or shield), stub wings, shoulder armour, mostly faceted, big core | layered flank plates |
  | threat | long pointed hull, long nose prongs, swept, forward or delta wings, wing spikes | a pair of grooved cannons beside the nose |
  | spice | always has the second accent | tentacles (front ones curl forward, back ones curl back, with glowing tips), crystal shards, or a ring around the core |

- **New painter parts:** `ring`, `tentacle`, plus the `ACCENT2` material (organic or crystal parts
  in the second accent).
- **Output:** `PixelGenAlienPlans.regular_sheet()` and `PixelGenAlien.regular_sheet(params)`
  give Arkerion's `<name>_regular_enemy.png` (320×64, columns grunt → spice). From the
  command line:
  `alien_spike.gd -- --out=<dir> --sheet=<name> --seed=N --hue=H`.
  `--roster` renders a sheet with one roster per row.
- **Tests:**
  - hard alpha, mirrored silhouettes and at most 64 colours for every role
  - frame-filling widths per role
  - spreaders wider than grunts
  - the sheet is 320×64, and its columns match the single renders
  - three pixel-exact reference sheets in `tools/reference/aliens/` (regenerate with
    `unit_tests.gd -- --write-alien-references`)

Known gaps:
- Tanks look alike across rosters (hex or shield body plus flank engines).
- Threat cannons can read as extra engines.
- Spice rings are small.
- Elites, the mini-boss, the second animation frame and the app tab are A2–A4.

## 10. Procedural enemies: A2, elites, mini-boss, firing frame (2026-12-20)

- **Elites** (`elite_0`..`elite_3`, 128 px, `elite_sheet()` → `<name>_elite_enemy.png`, 512×128).
  Each grows a regular role, with more parts at once (`ELITE_PLANS`):

  | Elite | Base role | Adds |
  | --- | --- | --- |
  | 0 | grunt | cannons |
  | 1 | tank | plating and emitters |
  | 2 | threat | cannons, split or forward wings |
  | 3 | spice | tentacles and crystals, bigger hull |

  `ship(..., detail)` adds second panel insets on wings and body, side seams down the hull, more
  studs and circuits, and at least 50% faceted hulls.
- **Mini-boss** (`mini_boss`, 128 px, `<name>_mini_boss.png`), one of four kinds:
  - saucer: disc, rim pods, raised ring, dome, guns underneath
  - orb: sphere, diagonal armour plates, spikes, side engines, big centrepiece
  - creature: organic body, carapace, big eye, mandibles, tentacles all round
  - carrier: a big armoured ship with every weapon (`CARRIER_PLAN`)

  Its hitbox is the opaque-pixel bounds (`PixelGenAlien.hitbox()`), the same thing Arkerion's
  `MINI_BOSS_HITBOX_FRAMES` stores. The CLI writes it as `Rect2(x, y, w, h)` in
  `<name>_mini_boss_hitbox.txt`.
- **Firing frame.** Arkerion shows a regular enemy's second row for 0.3 s when it fires or dives
  (`enemy.gd`, `_alt_frame`). Frame 1 is that pose:
  - a flash at every muzzle (cannons, emitters, prongs, or the nose)
  - a longer flame at every exhaust
  - every glow brighter

  `regular_sheet(..., frames = 2)` gives 320×128. Arkerion uses it once that planet's
  `"anim_rows"` is set to 2 in `planet_data.gd`.
- **CLI** (`tools/alien_spike.gd`):
  - `--sheet=<name> --seed=N --hue=H [--frames=2]` writes the regular sheet, the elite sheet,
    the mini-boss and its hitbox file.
  - `--full` previews whole rosters.
- **Tests:**
  - sizes and frame sizes per role, hard alpha and mirroring for elites and mini-bosses
  - the firing row sits under an unchanged normal row
  - elite sheet 512×128, the mini-boss hitbox inside the frame
  - pixel-exact references for the 2-frame regular sheet, the elite sheet and the mini-boss of
    three rosters
  - the test now fails if the generator script doesn't compile

**Elite tuning (same day).** Elites used only 16 colours per sprite, against about 54 in
Arkerion's. Three changes for 128 px designs:
- **Tiled armour** (`Painter.tile_cells`): a mirrored Voronoi pattern splits every hull, body and
  wing into irregular plates with engraved edges and their own tone. Saucer, orb and creature
  mini-bosses get it too.
- **Core channels** (`Painter.inlay`): a recessed strip on the hull, tiled in the second accent,
  some plates glowing, framed by an accent rim. The shape varies per elite: slit, diamond, twin,
  chest or none.
- **Palette:** a 12-step metal ramp. Half the factions tint elite and mini-boss armour in the
  accent or second accent.

Now 19–34 colours per elite, with surface detail everywhere. Regular sheets are unchanged
(their references still match).

Known gaps:
- Elites are still a step below Arkerion's hand-painted 128 px art, especially the plainer tanks.
- Mini-bosses have no firing frame, because Arkerion draws one frame.
- The mini-boss atlas (`mini_bosses.png`) isn't written yet. That fits with the galaxy export (A3).

## 11. Procedural enemies: A3, planet families and galaxy factions (2026-12-20)

- **Planet-group families** (`PixelGenAlienPlans.FAMILIES`, one per `PLANET_GROUPS` entry):

  | Group | Preferred shapes | Spice | Mini-boss |
  | --- | --- | --- | --- |
  | artificial | blocky, faceted, busy circuits | ring | carrier |
  | barren | heavy, faceted, warm metal, few circuits | crystals | orb |
  | small_bodies | angular, faceted, warm metal | crystals | orb |
  | giants | rounded, unfaceted, metal leaning to the accent | tentacles | creature |
  | stars | arrow-shaped, swept wings, hot cores | ring | saucer |
  | phenomena | wasp-like, crescent wings, eye cores, always a second accent | crystals | saucer |
  | worlds | no bias | — | — |

  A family sets the faction's preferred hull, body, wings and core, its facet and circuit ranges,
  metal tone, preferred spice extra and preferred mini-boss kind. Roles still follow the 70%
  preference rule.
- **Galaxy factions:** `faction(seed, {"galaxy": G})` takes the shared look (metal, second
  accent, trim, facets, circuits, light colour, elite tint) from the galaxy seed, so every planet
  of a galaxy looks like one faction. Shapes stay per planet.
- **Rosters** (`PixelGenEnemyRoster`):
  - `source = &"generated"`, plus `alien_seed`, `family`, `galaxy_seed`, `frames` and
    `mini_kind`. Defaults keep old roster files loading as library rosters.
  - `PixelGenEnemyRoster.generated()` makes one.
  - `sheets()` and `export()` need no library and also write `<name>_mini_boss_hitbox.txt`.
  - `slots()` gives `alien/<role>` ids.
- **Galaxies:**
  - `PixelGenGalaxyStyle.alien_rosters(planet_params)` gives one roster per planet. The family
    comes from the planet's group, the accent from the planet's palette (`palette_hue`), and the
    galaxy seed is shared.
  - Mini-boss kinds are spread out: a planet whose own kind is already the most used gets the
    least used one.
  - `mini_boss_atlas()` builds Arkerion's `mini_bosses.png` layout.
- **Export:**
  - `PixelGenExporter.batch_galaxy(..., aliens = true, frames)` writes each planet's generated
    enemies, plus `mini_bosses.png` and `mini_boss_hitboxes.txt` (a ready-made
    `const MINI_BOSS_HITBOX_FRAMES: Array[Rect2] = [...]`).
  - `batch_export.gd --galaxy=... --aliens [--frames=2]`.
  - `alien_spike.gd --galaxy="<style>" [--galaxy-seed=N] [--count=N]` previews a galaxy without
    rendering planets.
- **Tests (`_alien_galaxies`):** family preferences, no-option factions unchanged, galaxy-shared
  look, generated roster files and reload, galaxy rosters deterministic and following planet
  groups, mini-boss kinds spread evenly, accents near the galaxy colour, atlas and hitbox file.
  All earlier references are unchanged.

Not covered: `batch_galaxy` with `aliens` wasn't run end to end, because it renders planets and
so needs a window. Its enemy part is the tested roster export plus the atlas writer.

## 12. Procedural enemies: A4, the ALIENS tab (2026-12-20)

- **Third mode, ALIENS**, next to PLANET and GALAXY.
  - **Left:**
    - ENEMIES FROM: GENERATED (default) or SPRITE LIBRARY. Remembered.
    - Roster SEED with NEW.
    - FAMILY: AUTO follows the planet on show, or NONE, or any planet group.
    - FIRING ROW: regular sheets get the 320×128 firing pose. Remembered.
    - The library folder controls, shown only for library rosters.
  - **Centre:**
    - The 10 slots: regulars at 1.5×, elites and the mini-boss at 1×.
    - With FIRING ROW on, regulars alternate with their firing pose.
    - Click a slot to select it.
    - A VARIANTS row offers 8 choices for that slot, with MORE for the next 8:
      - generated rosters: other shape seeds (`PixelGenAlienPlans.variant_seeds`)
      - library rosters: the next designs of the slot's pool
  - **Inspector:**
    - SELECTED: slot, size, shape seed (marked when changed), family, mini-boss kind and hitbox.
      RESET SLOT.
    - COLOURS: HUE and MATCH PLANET COLOUR; the library recolour sliders show only for library
      rosters.
    - ROSTER: save, load, EXPORT ENEMIES.
- **Per-slot variants:** `PixelGenEnemyRoster.variants` (role → shape seed) goes into the plans as
  `opts.variants`. That slot's shape comes from its own seed, while the faction look stays the
  roster's. Variants are saved in roster files.
- **Ties to the other modes:**
  - PLANET: the strip under the planet shows the same roster. Clicking a generated enemy opens
    ALIENS on that slot; library enemies still swap on click. The PLANET inspector's ENEMIES
    section now points to the ALIENS tab.
  - GALAXY: cards and the selected-planet panel show each planet's roster from the current
    source (`galaxy.alien_rosters` for generated). Opening a planet brings its roster along.
  - The galaxy export writes generated enemies, `mini_bosses.png` and the hitbox list.
- **Rendering:** sprites are cached by everything that decides their pixels (`_roster_image`), so
  switching modes and variants doesn't re-render.
- **Tests:**
  - `app_smoke.gd` covers: generated by default, the ALIENS grid, FAMILY AUTO, 10 cells at the
    right sizes, variants, the strip matching the grid, the firing row, generated export and
    hitbox, roster save/load with variants, RESET SLOT, galaxy cards and export with generated
    enemies and the atlas, opening a galaxy planet, the grid fitting its column. The library
    checks now switch to SPRITE LIBRARY first.
  - The app's `--selftest` checks the three modes and a generated export.

## 13. Part kit: enemies assembled from drawn parts

The painted generator (§8–§12) wasn't good enough: one body plan, a rendered look, no character.
Generated enemies are now assembled from a part kit drawn with PixelLab
(`docs/pixellab-part-prompts.md`). The painted generator stays as the fallback.

- **Kit:** `part_library/S/` (parts for 64 px regulars) and `part_library/L/` (128 px elites and
  mini-bosses). Each PNG is a sheet of one part kind, named by part number (`S1_*` hulls,
  `S2_*` organic bodies, `S3_*` wings, `S4_*` engine pods, `S6_*` claws, `S7_*` tentacles,
  `S8_*` cores, `S9_*` spikes, `S10_*` armour plates, `L11_*` mini-boss centrepieces).
  `part_library/` is the user's own art, kept local; it is not in git.
- **`PixelGenAlienKit`** (`addons/pixelgen/enemies/alien_kit.gd`):
  - **Slicing:** each sheet is cut along empty rows and columns (recursive XY cut), so any layout
    works. Specks, merged neighbours (over 1.6× the sheet's median size) and parts that break
    their kind's rules are dropped: cores must be round (PixelLab drew some as tiny ships),
    engine pods must have their exhaust at the top. The small weapons (`S5`) are skipped: too
    small to read.
  - **Measuring:** size, fill, aspect, share of magenta (organic) and cyan (glow), the root row
    of paired parts, and a "batch" (the shape group in the sheet).
  - **Bodies:** the five roles of one roster are chosen together, so none repeats. Each role
    scores bodies by fit (grunt about 34 px wide, spreader wide, tank big and solid, threat tall,
    spice organic), by organic or mechanical (the faction's lean, from its planet group), by
    likeness to the faction's anchor body (same shape batch, close features), plus a seeded
    random share. Elites and the mini-boss do the same with the large parts. The mini-boss
    uses a centrepiece, picked by its kind (saucer, orb, creature, carrier), so galaxy spreading
    still gives different ones.
  - **Add-ons:** 0–2 mirrored pairs per role (engines, wings, plates, spikes on hulls; claws,
    tentacles, spikes on organic bodies). Each is tucked behind the body edge at a height set
    by its kind, root under the edge. Pairs that would leave the frame are dropped.
  - **Recolour:** grey goes to the faction metal (same rules as the painted look), cyan to the
    accent, magenta to the second accent (a near shade of the accent for one-colour factions).
    Shading and outline are kept as drawn.
  - **Firing pose:** glow brightens and a small muzzle flash appears under the nose.
- **Use:** `PixelGenAlienPlans.render` with `opts.style = &"kit"` assembles from the kit when
  there is one, and paints otherwise. `opts.kit_dir` picks another kit folder.
  `PixelGenEnemyRoster.style` (default `&"kit"`) feeds it, so rosters, galaxy rosters, exports,
  variants and the ALIENS tab all work unchanged. Old roster files load as kit rosters.
- **App:** ALIENS settings have a PART KIT toggle (saved as `enemies/style`). Off paints the
  enemies. The toggle is disabled when no kit is found.
- **CLI:** `batch_export.gd --aliens` uses the kit; add `--painted` to paint.
  `alien_spike.gd --full --kit [--family=<group>]` previews kit rosters.
- **Tests:**
  - `unit_tests.gd` `_alien_kit()` builds a small made-up kit in `user://` (no drawn art
    needed) and checks:
    - slicing and the drop rules
    - measuring
    - determinism and hard alpha
    - cyan recoloured
    - fit in the frame
    - the firing pose
    - five different regulars
    - 128 px elites and mini-boss
    - falling back to painting without a kit
  - `app_smoke.gd`: the PART KIT toggle, when the kit is present.
- **Known limits:**
  - Regulars are drawn at 32–48 px, so they fill less of the 64 px frame than Arkerion's
    hand-made ones.
  - The right-side add-on is a mirror of the left one, so its light falls from the top-right.
  - Rosters in one galaxy can still share a large body now and then.
