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

### Regression check

`tools/render_planets.gd` renders every planet type at fixed seeds and compares the
result pixel-for-pixel with `tools/reference/`. Run it after upgrading Godot or editing a shader
(it needs a real renderer, so don't pass `--headless`):

```bash
Godot --path . --script res://tools/render_planets.gd -- --out=/tmp/pp_render --compare=$PWD/tools/reference
```

It exits with code 1 and prints `DIFF` lines if anything changed. If a change is intended,
copy the new PNGs from `--out` into `tools/reference/`.
