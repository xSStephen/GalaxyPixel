@tool
class_name PixelGenGalaxyStyle
extends Resource
## A galaxy's look: which planet types appear and how often, plus a shared colour
## theme, so every planet made from one galaxy seed clearly belongs together.
##
##     var params := style.planet_params(0)   # planet 1 of the galaxy
##
## Planet i is fully determined by (galaxy_seed, i) and the style's settings.
## Never change these defaults: saved styles leave default values out.

const PixelGenAlienPlans_ := preload("res://addons/pixelgen/enemies/alien_plans.gd")

@export var display_name := "New galaxy"
@export var galaxy_seed: int = 1
## Generator id -> weight. 0 or missing = never; 2 = twice as often as 1.
@export var planet_types: Dictionary = {}

@export_group("Colours")
## The galaxy's colour. Palettes lean towards its hue. Same idea as the
## "color" field in Arkerion's galaxy files.
@export var color := Color(0.4, 0.7, 1.0)
## 0 = planets keep their own colours; 1 = every palette is fully in the galaxy colour.
## In between, each colour is mixed between its own and the galaxy-coloured version.
@export_range(0.0, 1.0) var tint := 0.6
## How far each planet's hue may wander from the galaxy colour (fraction of the colour wheel).
@export_range(0.0, 0.5) var hue_spread := 0.05
@export_range(0.0, 2.0) var saturation := 1.0
@export_range(0.0, 2.0) var brightness := 1.0
## Start each palette from the planet type's own colours (true) or a random palette from the planet's seed (false).
@export var start_from_type_colors := true

@export_group("Enemies")
## Metal tint of the planets' enemies; their accents take the galaxy colour.
## With tint 0 (planets in their own colours) enemies keep theirs too.
@export_range(0.0, 1.0) var enemy_tint := 0.15
## How strongly multi-coloured enemies are pulled onto the galaxy colour (0..1).
@export_range(0.0, 1.0) var enemy_unify := 0.7

@export_group("Extras")
## Chance (0..1) that a planet gets an atmosphere halo / rings / moons / aurora / shield (see PixelGenParams.extras).
@export_range(0.0, 1.0) var halo_chance := 0.0
@export_range(0.0, 1.0) var rings_chance := 0.0
@export_range(0.0, 1.0) var moons_chance := 0.0
@export_range(0.0, 1.0) var aurora_chance := 0.0
@export_range(0.0, 1.0) var shield_chance := 0.0

@export_group("Shapes")
## Shader value -> Vector2(min, max): narrows a value the planet type already
## varies per seed, e.g. {"cloud_cover": Vector2(0.28, 0.4)} for cloudier worlds
## (lower cloud_cover = more cloud). Layers that don't vary it are left alone.
@export var value_ranges: Dictionary = {}


## Enemy rosters for planets 1..`count` (see PixelGenEnemyRoster): designs are
## picked by seed without repeats inside the galaxy while the library has fresh
## ones, and recoloured to the galaxy colour with a little per-planet variation.
func enemy_rosters(library: PixelGenSpriteLibrary, count: int) -> Array[PixelGenEnemyRoster]:
	var used := {}
	var out: Array[PixelGenEnemyRoster] = []
	for i in count:
		var s := PixelGenSeedStream.new(galaxy_seed).derive("planet/%d/enemies" % i)
		var r := PixelGenEnemyRoster.pick(library, s.derive("designs").next_u32(), used)
		r.recolor = tint > 0.0
		r.hue = fposmod(color.h + s.derive("hue").range_f(-hue_spread, hue_spread), 1.0)
		r.body_tint = enemy_tint
		r.unify = enemy_unify
		out.append(r)
	return out


## Procedural enemy rosters for the given planets (planet_params() results, in
## order): one galaxy look shared by every planet (metal, accents, trim), shapes
## following each planet's group (PixelGenAlienPlans.FAMILIES), and accents in
## each planet's own palette colour. Mini-boss kinds are spread out: a planet
## whose own kind is already the most used gets the least used one instead.
## Same galaxy seed, same rosters.
func alien_rosters(planets: Array) -> Array[PixelGenEnemyRoster]:
	var out: Array[PixelGenEnemyRoster] = []
	var kinds := PixelGenAlienPlans_.MINI_BOSSES
	var used := {}
	for k in kinds:
		used[k] = 0
	for i in planets.size():
		var p: PixelGenParams = planets[i]
		var s := PixelGenSeedStream.new(galaxy_seed).derive("planet/%d/aliens" % i)
		var gen := PixelGenRegistry.find(p.generator_id) if p else null
		var family: StringName = gen.get_group() if gen else &""
		var fallback := fposmod(color.h + s.derive("hue").range_f(-hue_spread, hue_spread), 1.0)
		var hue := PixelGenEnemyRoster.palette_hue(p.colors, fallback) if p and not p.colors.is_empty() else fallback
		var r := PixelGenEnemyRoster.generated(s.derive("seed").next_u32(), hue, family, galaxy_seed)
		var own := PixelGenAlienPlans_.mini_kind(r.alien_seed, r.alien_opts())
		var least: int = used.values().min()
		if used[own] > least:
			for k in kinds:
				if used[k] == least:
					r.mini_kind = k
					break
		used[r.mini_kind if not r.mini_kind.is_empty() else own] += 1
		out.append(r)
	return out


## Arkerion's mini-boss atlas for a galaxy: one 128 px frame per roster, side
## by side (like "mini_bosses.png"), and each frame's hitbox (opaque bounds).
static func mini_boss_atlas(rosters: Array) -> Dictionary:
	var img := Image.create_empty(maxi(1, rosters.size()) * 128, 128, false, Image.FORMAT_RGBA8)
	var rects: Array[Rect2i] = []
	for i in rosters.size():
		var sheets: Dictionary = (rosters[i] as PixelGenEnemyRoster).sheets(null)
		var mini: Image = sheets.mini_boss
		img.blit_rect(mini, Rect2i(0, 0, 128, 128), Vector2i(i * 128, 0))
		rects.append(mini.get_used_rect())
	return {"image": img, "hitboxes": rects}


## A file name for this style, e.g. "galaxy_a_debris.galaxy.tres".
func file_name() -> String:
	var out := ""
	for ch in display_name.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return (out if not out.is_empty() else "galaxy") + ".galaxy.tres"


## The generators this style can pick, in a fixed order.
func generator_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in _weights():
		ids.append(id)
	# Sort as text: sorting StringNames compares internal pointers, which differ
	# between runs and would make the same seed pick different planet types.
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


## Weight per available generator (keys normalised to StringName; zero weights dropped).
func _weights() -> Dictionary:
	var out := {}
	for key in planet_types:
		var id := StringName(key)
		if float(planet_types[key]) > 0.0 and PixelGenRegistry.find(id):
			out[id] = float(planet_types[key])
	return out


## Params for planet `index` (0-based) of this galaxy. `attempt` > 0 gives a
## different planet of the same type, used when a seed is rejected.
func planet_params(index: int, size_px := 100, attempt := 0) -> PixelGenParams:
	var stream := PixelGenSeedStream.new(galaxy_seed).derive("planet/%d" % index)
	var gen := _pick_generator(stream.derive("type"))
	if gen == null:
		return null
	var seed_key := "seed" if attempt == 0 else "seed/%d" % attempt
	var random_seed := stream.derive(seed_key).next_u32()
	var p := gen.make_params(random_seed)
	p.size_px = size_px
	var base := gen.default_colors() if start_from_type_colors \
		else gen.random_colors(PixelGenSeedStream.new(random_seed).derive("palette"))
	var jitter := stream.derive(seed_key + "/hue").range_f(-hue_spread, hue_spread)
	p.colors = themed_palette(base, color.h + jitter, tint, saturation, brightness)
	for extra in [["halo", halo_chance], ["rings", rings_chance], ["moons", moons_chance], ["aurora", aurora_chance], ["shield", shield_chance]]:
		if extra[1] > 0.0 and stream.derive(seed_key + "/" + extra[0]).range_f(0.0, 1.0) < extra[1]:
			p.extras.append(extra[0])
	for uniform in value_ranges:
		var r: Vector2 = value_ranges[uniform]
		var value := stream.derive(seed_key + "/value/" + uniform).range_f(r.x, r.y)
		for key in gen.seeded_values():
			if key.get_slice("/", 1) == uniform:
				p.overrides[key] = value
	return p


func _pick_generator(s: PixelGenSeedStream) -> PixelGenerator:
	var weights := _weights()
	var ids := generator_ids()
	var total := 0.0
	for id in ids:
		total += weights[id]
	if total <= 0.0:
		return null
	var r := s.next_float() * total
	for id in ids:
		r -= weights[id]
		if r < 0.0:
			return PixelGenRegistry.find(id)
	return PixelGenRegistry.find(ids[-1])


## Turns a palette towards `target_hue` while keeping its light/dark structure.
## First every colour's hue is rotated by the same amount so the palette's
## average hue lands on the target (so its own hue steps are kept); then each
## colour is mixed between its original and that rotated version by `tint_amount`.
## Mixing (instead of turning the hue part of the way) never passes through
## unrelated hues: an orange planet in a blue galaxy goes greyish-blue, not green.
## Nearly grey palettes (e.g. rocky moons) are given a light coat of the target hue.
static func themed_palette(colors: PackedColorArray, target_hue: float, tint_amount: float,
		saturation_scale := 1.0, brightness_scale := 1.0) -> PackedColorArray:
	# Average hue on the colour wheel, weighted by how colourful each colour is.
	var sum := Vector2.ZERO
	var sat_total := 0.0
	for c in colors:
		var w := c.s * c.v
		sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * w
		sat_total += c.s
	var greyish := colors.is_empty() or sat_total / colors.size() < 0.15 or sum.length() < 0.001
	var mean_hue := fposmod(sum.angle() / TAU, 1.0)
	var delta := fposmod(target_hue, 1.0) - mean_hue
	var out := PackedColorArray()
	for c in colors:
		var themed: Color
		if greyish:
			themed = Color.from_hsv(fposmod(target_hue, 1.0), clampf(c.s + 0.25, 0.0, 1.0), c.v, c.a)
		else:
			themed = Color.from_hsv(fposmod(c.h + delta, 1.0), c.s, c.v, c.a)
		var mixed := c.lerp(themed, tint_amount)
		if saturation_scale != 1.0 or brightness_scale != 1.0:
			# Only go through HSV when needed; the round trip isn't exact.
			mixed = Color.from_hsv(mixed.h, clampf(mixed.s * saturation_scale, 0.0, 1.0),
				clampf(mixed.v * brightness_scale, 0.0, 1.0), c.a)
		out.append(mixed)
	return out
