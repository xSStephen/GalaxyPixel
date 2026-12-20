@tool
class_name PixelGenShaderPlanet
extends PixelGenerator
## Generic generator for every planet type described by a PixelGenPlanetDef.

## Uniforms the generator sets itself; never offered as tunable params.
const DRIVEN_UNIFORMS: Array[StringName] = [&"pixels", &"seed", &"time", &"light_origin", &"rotation", &"should_dither"]

var def: PixelGenPlanetDef
## The type with extra layers added, one per combination of extras.
var _variants := {}

## Extra layers any planet can have (see PixelGenParams.extras).
const EXTRAS: Array[StringName] = [&"halo", &"rings", &"moons", &"aurora", &"shield"]
const HALO_SCALE := 1.3
const RINGS_SCALE := 3.0
const MOONS_SCALE := 2.4
const SHIELD_SCALE := 1.25
const SHIELD_SHADER := preload("res://addons/pixelgen/planets/shaders/shield.gdshader")
const AURORA_SHADER := preload("res://addons/pixelgen/planets/shaders/aurora.gdshader")
const MOONS_SHADER := preload("res://addons/pixelgen/planets/shaders/moons.gdshader")
const HALO_SHADER := preload("res://addons/pixelgen/planets/shaders/halo.gdshader")
const RING_SHADER := preload("res://addons/pixelgen/planets/shaders/gas_ring.gdshader")


func _init(planet_def: PixelGenPlanetDef = null) -> void:
	def = planet_def


func get_id() -> StringName:
	return def.id


func get_display_name() -> String:
	return def.display_name


func get_group() -> StringName:
	return def.group


func get_category() -> StringName:
	return &"planet"


func frame_size(p: PixelGenParams) -> Vector2i:
	return Vector2i(Vector2(p.size_px, p.size_px) * def_for(p).canvas_scale)


func frame_origin(p: PixelGenParams) -> Vector2:
	return p.size_px * 0.5 * (def_for(p).canvas_scale - 1) * Vector2.ONE


func create_node(p: PixelGenParams) -> Node2D:
	var node := PixelGenPlanetNode.new()
	node.name = String(def.id).replace(".", "_")
	node.setup(def_for(p))
	apply(node, p)
	return node


func apply(node: Node2D, p: PixelGenParams) -> void:
	var planet := node as PixelGenPlanetNode
	var drawn := def_for(p)
	if planet.def != drawn:
		planet.setup(drawn) # extras were switched on or off
	var amount := float(p.size_px)
	var shader_seed := _shader_seed(p)
	var stream := PixelGenSeedStream.new(p.random_seed)
	# Format 0: the same numbers PixelPlanets got from seed(sd) followed by randf_range().
	var legacy_rng := RandomNumberGenerator.new()
	legacy_rng.seed = p.random_seed

	for layer in drawn.layers:
		var rect := planet.get_layer_rect(layer.name)
		var mat := rect.material as ShaderMaterial
		mat.set_shader_parameter("pixels", amount * layer.scale)
		rect.size = Vector2(amount, amount) * layer.scale
		if layer.scale != 1.0:
			rect.position = -Vector2.ONE * amount * (layer.scale - 1.0) * 0.5
		if layer.uses_seed:
			mat.set_shader_parameter("seed", shader_seed)
		for uniform in layer.seeded_ranges:
			var r: Vector2 = layer.seeded_ranges[uniform]
			var value: float
			if p.format_version == 0:
				value = legacy_rng.randf_range(r.x, r.y)
			else:
				value = stream.derive("%s/%s" % [layer.name, uniform]).range_f(r.x, r.y)
			mat.set_shader_parameter(uniform, value)
		if layer.uses_dither:
			mat.set_shader_parameter("should_dither", p.dither)
		if p.custom_light and layer.uses_light:
			mat.set_shader_parameter("light_origin", p.light)
		if p.custom_rotation and layer.uses_rotation:
			mat.set_shader_parameter("rotation", p.rotation + layer.rotation_offset)
		rect.visible = not p.hidden_layers.has(layer.name)

	if not p.colors.is_empty():
		_apply_colors(planet, p.colors)
	if drawn != def:
		var extra := _extra_colors(p.colors if not p.colors.is_empty() else default_colors())
		if planet.get_layer_rect("Halo"):
			planet.get_layer_material("Halo").set_shader_parameter("colors", extra.halo)
		if planet.get_layer_rect("Rings"):
			planet.get_layer_material("Rings").set_shader_parameter("colors", extra.rings)
			planet.get_layer_material("Rings").set_shader_parameter("dark_colors", extra.rings_dark)
		if planet.get_layer_rect("Aurora"):
			planet.get_layer_material("Aurora").set_shader_parameter("colors", extra.aurora)
		if planet.get_layer_rect("Shield"):
			planet.get_layer_material("Shield").set_shader_parameter("colors", extra.shield)
		if planet.get_layer_rect("Moons"):
			planet.get_layer_material("Moons").set_shader_parameter("colors", extra.moons)

	for key: String in p.overrides:
		var parts := key.split("/", true, 1)
		if parts.size() == 2 and planet.get_layer_rect(parts[0]):
			planet.get_layer_material(parts[0]).set_shader_parameter(parts[1], p.overrides[key])


## Whether this type can have the extra (a type with its own ring gets no extra rings).
func supports_extra(extra: StringName) -> bool:
	if not def.allowed_extras.has(String(extra)):
		return false
	return extra != &"rings" or def.get_layer("Ring") == null


## The type as drawn for `p`: itself, or a variant with the extra layers on top.
func def_for(p: PixelGenParams) -> PixelGenPlanetDef:
	var wanted: Array[StringName] = []
	for e in EXTRAS:
		if p.extras.has(String(e)) and supports_extra(e):
			wanted.append(e)
	if wanted.is_empty():
		return def
	var key := ",".join(wanted)
	if not _variants.has(key):
		var v := PixelGenPlanetDef.new()
		v.id = def.id
		v.display_name = def.display_name
		v.group = def.group
		v.sort_order = def.sort_order
		v.color_bindings = def.color_bindings
		v.palette_recipe = def.palette_recipe
		v.allowed_extras = def.allowed_extras
		v.min_coverage = def.min_coverage
		v.gui_zoom = def.gui_zoom
		v.layers = def.layers.duplicate()
		v.canvas_scale = def.canvas_scale
		if &"rings" in wanted:
			v.layers.append(_rings_layer())
			v.canvas_scale = max(v.canvas_scale, RINGS_SCALE)
		if &"halo" in wanted:
			v.layers.append(_halo_layer())
			v.canvas_scale = max(v.canvas_scale, HALO_SCALE)
		if &"aurora" in wanted:
			v.layers.append(_aurora_layer())
		if &"shield" in wanted:
			v.layers.append(_shield_layer())
			v.canvas_scale = max(v.canvas_scale, SHIELD_SCALE)
		if &"moons" in wanted:
			v.layers.append(_moons_layer())
			v.canvas_scale = max(v.canvas_scale, MOONS_SCALE)
		_variants[key] = v
	return _variants[key]


static func _halo_layer() -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = "Halo"
	layer.material = ShaderMaterial.new()
	layer.material.shader = HALO_SHADER
	var values := {"planet_scale": HALO_SCALE, "light_origin": Vector2(0.39, 0.39), "halo_width": 0.08,
		"rim_width": 0.035, "night_fade": 0.7}
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	layer.scale = HALO_SCALE
	layer.uses_seed = false
	layer.uses_rotation = false
	layer.uses_dither = true
	layer.live_time = PixelGenPlanetLayer.LiveTime.NONE
	layer.loop_time = PixelGenPlanetLayer.LoopTime.NONE
	return layer


## A hexagonal energy bubble just above the surface; cell size and impacts picked by the seed.
static func _shield_layer() -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = "Shield"
	layer.material = ShaderMaterial.new()
	layer.material.shader = SHIELD_SHADER
	var values := {"planet_scale": SHIELD_SCALE, "time_speed": 1.0, "bubble": 0.56, "cells": 9.0, "strength": 0.6,
		"impacts": 2.0, "rotation": 0.0}
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	layer.scale = SHIELD_SCALE
	layer.uses_light = false
	layer.uses_dither = true
	layer.live_time = PixelGenPlanetLayer.LiveTime.CONSTANT
	layer.live_time_scale = 0.002
	layer.loop_time = PixelGenPlanetLayer.LoopTime.TAU_TIMES_SPEED
	layer.seeded_ranges = {"cells": Vector2(6.0, 12.99), "impacts": Vector2(1.0, 3.99), "rotation": Vector2(0.0, 1.0)}
	return layer


## Ribbons of light round both poles; height, waves and latitude picked by the seed.
static func _aurora_layer() -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = "Aurora"
	layer.material = ShaderMaterial.new()
	layer.material.shader = AURORA_SHADER
	var values := {"light_origin": Vector2(0.39, 0.39), "time_speed": 1.0, "latitude": 0.55, "height": 0.16,
		"waves": 4.0, "day_fade": 0.45, "rotation": 0.0}
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	layer.uses_dither = true
	layer.live_time = PixelGenPlanetLayer.LiveTime.CONSTANT
	layer.live_time_scale = 0.002
	layer.loop_time = PixelGenPlanetLayer.LoopTime.TAU_TIMES_SPEED
	layer.seeded_ranges = {"latitude": Vector2(0.45, 0.62), "height": Vector2(0.13, 0.22), "waves": Vector2(2.0, 5.99)}
	return layer


## 1-3 moons, one orbit per loop; count, size and tilt picked by the seed.
static func _moons_layer() -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = "Moons"
	layer.material = ShaderMaterial.new()
	layer.material.shader = MOONS_SHADER
	var values := {"planet_scale": MOONS_SCALE, "light_origin": Vector2(0.39, 0.39), "time_speed": 1.0,
		"count": 2.0, "moon_size": 0.08, "tilt": 0.3}
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	layer.scale = MOONS_SCALE
	layer.uses_rotation = false
	layer.uses_dither = true
	layer.live_time = PixelGenPlanetLayer.LiveTime.CONSTANT
	layer.live_time_scale = 0.002
	layer.loop_time = PixelGenPlanetLayer.LoopTime.TAU_TIMES_SPEED
	layer.seeded_ranges = {"count": Vector2(1.0, 3.99), "moon_size": Vector2(0.08, 0.15), "tilt": Vector2(-0.5, 0.5)}
	return layer


## Gas Giant 2's ring, its tilt, width and slant picked by the seed.
static func _rings_layer() -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = "Rings"
	layer.material = ShaderMaterial.new()
	layer.material.shader = RING_SHADER
	var values := {"light_origin": Vector2(0.39, 0.39), "time_speed": 0.2, "light_border_1": 0.52,
		"light_border_2": 0.62, "ring_width": 0.11, "ring_perspective": 6.0, "scale_rel_to_planet": 6.0,
		"n_colors": 3, "size": 15.0, "OCTAVES": 4, "rotation": 0.7}
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	layer.scale = RINGS_SCALE
	layer.rotation_offset = 0.7
	layer.live_time = PixelGenPlanetLayer.LiveTime.CONSTANT
	layer.live_time_scale = 0.004
	layer.loop_time = PixelGenPlanetLayer.LoopTime.RING
	layer.seeded_ranges = {"ring_width": Vector2(0.08, 0.13), "rotation": Vector2(0.3, 1.1), "ring_perspective": Vector2(4.5, 8.0)}
	return layer


## Shield: an energy colour opposite the planet's most colourful one.
static func _shield_colors(palette: PackedColorArray) -> PackedColorArray:
	var vivid := palette[0]
	for c in palette:
		if c.s * c.v > vivid.s * vivid.v:
			vivid = c
	var h := fposmod(vivid.h + 0.5, 1.0)
	return PackedColorArray([Color.from_hsv(h, 0.25, 1.0), Color.from_hsv(h, 0.6, 0.95), Color.from_hsv(h + 0.03, 0.7, 0.6)])


static func _aurora_colors(palette: PackedColorArray) -> PackedColorArray:
	var vivid := palette[0]
	for c in palette:
		if c.s * c.v > vivid.s * vivid.v:
			vivid = c
	var h := fposmod(vivid.h + 0.4, 1.0)
	return PackedColorArray([Color.from_hsv(h, 0.35, 1.0), Color.from_hsv(h + 0.03, 0.7, 0.9), Color.from_hsv(h + 0.08, 0.8, 0.6)])


## Colours for the extra layers, picked from the planet's palette by brightness.
static func _extra_colors(palette: PackedColorArray) -> Dictionary:
	var by_light := Array(palette)
	by_light.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() > b.get_luminance())
	var n := by_light.size()
	var pick := func(f: float) -> Color: return by_light[clampi(roundi(f * (n - 1)), 0, n - 1)]
	var bright: Color = pick.call(0.0)
	var mid: Color = pick.call(0.25)
	var glow := Color.from_hsv(mid.h, clampf(mid.s * 0.8, 0.0, 0.6), clampf(mid.v * 1.15, 0.0, 1.0))
	return {
		"halo": PackedColorArray([bright.lightened(0.35), glow, Color(glow, 0.55)]),
		"rings": PackedColorArray([pick.call(0.0), pick.call(0.2), pick.call(0.4)]),
		"rings_dark": PackedColorArray([pick.call(0.55), pick.call(0.75), pick.call(1.0)]),
		# Aurora: opposite the planet's most colourful colour, so it stands out.
		"aurora": _aurora_colors(palette),
		"shield": _shield_colors(palette),
		# Moons: greyed versions of the palette, light -> dark.
		"moons": PackedColorArray([0.15, 0.5, 0.85].map(func(f: float) -> Color:
			var c: Color = pick.call(f)
			return Color.from_hsv(c.h, c.s * 0.35, clampf(0.25 + c.v * 0.7, 0.0, 1.0)))),
	}


func set_loop_time(node: Node2D, t: float) -> void:
	(node as PixelGenPlanetNode).set_loop_time(t)


func set_live(node: Node2D, live: bool) -> void:
	(node as PixelGenPlanetNode).live_animation = live


func default_colors() -> PackedColorArray:
	var cols := PackedColorArray()
	for b in def.color_bindings:
		cols.append_array(def.get_layer(b.layers[0]).material.get_shader_parameter(b.uniform))
	return cols


func random_colors(rng: PixelGenSeedStream = null) -> PackedColorArray:
	var defaults := default_colors()
	if def.palette_recipe == null:
		return defaults
	if rng == null:
		rng = PixelGenSeedStream.new(randi())
	var cols: PackedColorArray = def.palette_recipe.new().generate(rng)
	# Some recipes make fewer colours than the palette holds (Galaxy: 6 of 7); keep the rest.
	while cols.size() < defaults.size():
		cols.append(defaults[cols.size()])
	return cols


func seeded_values() -> PackedStringArray:
	var out := PackedStringArray()
	for layer in def.layers:
		for uniform in layer.seeded_ranges:
			out.append("%s/%s" % [layer.name, uniform])
	return out


func checks_frames() -> bool:
	return def.min_coverage > 0.0


func accepts(frame: Image) -> bool:
	if def.min_coverage <= 0.0:
		return true
	var opaque := 0
	for y in frame.get_height():
		for x in frame.get_width():
			if frame.get_pixel(x, y).a > 0.0:
				opaque += 1
	# Compare against the body, not the whole canvas (rings make the frame bigger).
	var body := frame.get_width() / def.canvas_scale
	return opaque >= def.min_coverage * body * body


func preview_zoom() -> float:
	return def.gui_zoom


func layer_names() -> PackedStringArray:
	var names := PackedStringArray()
	for layer in def.layers:
		names.append(layer.name)
	return names


var _described: Array[Dictionary] = []


func describe_params() -> Array[Dictionary]:
	if _described.is_empty():
		_described = _describe()
	return _described


func _describe() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for layer in def.layers:
		var bound: Array[StringName] = []
		for b in def.color_bindings:
			if b.layers.has(layer.name):
				bound.append(b.uniform)
		for u: Dictionary in layer.material.shader.get_shader_uniform_list():
			if StringName(u.name) in DRIVEN_UNIFORMS or StringName(u.name) in bound:
				continue
			var entry := u.duplicate()
			entry.name = "%s/%s" % [layer.name, u.name]
			entry["default"] = layer.material.get_shader_parameter(u.name)
			out.append(entry)
	return out


## Seeds closer than ~0.01 give near-identical noise, and above ~500 GPUs start
## to disagree on a few pixels (measured Metal vs OpenGL), hence 1..100 in 0.01 steps.
const SHADER_SEED_MIN := 1.0
const SHADER_SEED_MAX := 100.0


func _shader_seed(p: PixelGenParams) -> float:
	if p.format_version == 0:
		# PixelPlanets: 1000 values in 0..9.99 (0 gives flat noise).
		return p.random_seed % 1000 / 100.0
	var s := PixelGenSeedStream.new(p.random_seed).derive("shader_seed")
	return snappedf(s.range_f(SHADER_SEED_MIN, SHADER_SEED_MAX), 0.01)


func _apply_colors(planet: PixelGenPlanetNode, colors: PackedColorArray) -> void:
	var start := 0
	for b in def.color_bindings:
		var slice := colors.slice(start, start + b.count)
		for layer_name in b.layers:
			planet.get_layer_material(layer_name).set_shader_parameter(b.uniform, slice)
		start += b.count
