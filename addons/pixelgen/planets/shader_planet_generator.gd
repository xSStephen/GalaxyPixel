@tool
class_name PixelGenShaderPlanet
extends PixelGenerator
## Generic generator for every planet type described by a PixelGenPlanetDef.

## Uniforms the generator sets itself; never offered as tunable params.
const DRIVEN_UNIFORMS: Array[StringName] = [&"pixels", &"seed", &"time", &"light_origin", &"rotation", &"should_dither"]

var def: PixelGenPlanetDef


func _init(planet_def: PixelGenPlanetDef = null) -> void:
	def = planet_def


func get_id() -> StringName:
	return def.id


func get_display_name() -> String:
	return def.display_name


func get_category() -> StringName:
	return &"planet"


func frame_size(p: PixelGenParams) -> Vector2i:
	return Vector2i(Vector2(p.size_px, p.size_px) * def.canvas_scale)


func frame_origin(p: PixelGenParams) -> Vector2:
	return p.size_px * 0.5 * (def.canvas_scale - 1) * Vector2.ONE


func create_node(p: PixelGenParams) -> Node2D:
	var node := PixelGenPlanetNode.new()
	node.name = String(def.id).replace(".", "_")
	node.setup(def)
	apply(node, p)
	return node


func apply(node: Node2D, p: PixelGenParams) -> void:
	var planet := node as PixelGenPlanetNode
	var amount := float(p.size_px)
	var shader_seed := _shader_seed(p)
	var stream := PixelGenSeedStream.new(p.random_seed)
	# Format 0: the same numbers PixelPlanets got from seed(sd) followed by randf_range().
	var legacy_rng := RandomNumberGenerator.new()
	legacy_rng.seed = p.random_seed

	for layer in def.layers:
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

	for key: String in p.overrides:
		var parts := key.split("/", true, 1)
		if parts.size() == 2 and planet.get_layer_rect(parts[0]):
			planet.get_layer_material(parts[0]).set_shader_parameter(parts[1], p.overrides[key])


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
