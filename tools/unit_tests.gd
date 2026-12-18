extends SceneTree
## Fast checks that need no renderer:
##   Godot --headless --path . --script res://tools/unit_tests.gd
## Exit code: 0 = all passed.

var _fails := 0


func _initialize() -> void:
	_seed_stream_golden()
	_seed_stream_keys()
	_shader_seeds()
	_palettes()
	_params_round_trip()
	_sheet_layouts()
	_galaxy_styles()
	print("unit_tests: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", what)


## These numbers decide every format-1 planet. If they change, every preset made
## with format 1 changes too, so this must never fail: add a new format instead.
## (Cross-checked against an independent Python implementation.)
func _seed_stream_golden() -> void:
	var golden := {
		0: [326572744, 3072924616, 1562916629],
		1234567: [2655607261, 3897823911, 3196802106],
		-1: [237140472, 174494881, 2469368541],
		9007199254740993: [1167063941, 930211156, 697343189],
	}
	for sd in golden:
		var s := PixelGenSeedStream.new(sd)
		var got := [s.next_u32(), s.next_u32(), s.next_u32()]
		_check(got == golden[sd], "seed stream golden values for %d: %s" % [sd, got])
	var d := PixelGenSeedStream.new(1234567).derive("Cloud/cloud_cover")
	_check([d.next_u32(), d.next_u32()] == [3198876450, 2096508969], "derived stream golden values")


func _seed_stream_keys() -> void:
	var a := PixelGenSeedStream.new(42).derive("palette").next_u32()
	var b := PixelGenSeedStream.new(42).derive("palette").next_u32()
	var c := PixelGenSeedStream.new(42).derive("shader_seed").next_u32()
	_check(a == b, "same key gives same stream")
	_check(a != c, "different keys give different streams")
	var ab := PixelGenSeedStream.new(42).derive("ab").next_u32()
	var a_b := PixelGenSeedStream.new(42).derive("a").derive("b").next_u32()
	_check(ab != a_b, "derive('a').derive('b') differs from derive('ab')")
	var s := PixelGenSeedStream.new(7)
	var lo := 1.0
	var hi := 0.0
	for i in 10000:
		var f := s.next_float()
		lo = min(lo, f)
		hi = max(hi, f)
	_check(lo >= 0.0 and hi < 1.0 and lo < 0.001 and hi > 0.999, "next_float covers [0, 1): %f..%f" % [lo, hi])


func _shader_seeds() -> void:
	var gen := PixelGenRegistry.find(&"planet.terran_wet") as PixelGenShaderPlanet
	var seen := {}
	var ok := true
	for sd in 20000:
		var p := gen.make_params(sd)
		var v := gen._shader_seed(p)
		ok = ok and v >= 1.0 and v <= 100.0 and is_equal_approx(v, snappedf(v, 0.01))
		seen[v] = true
	_check(ok, "format 1 shader seeds stay in 1..100 at 0.01 steps")
	_check(seen.size() > 8000, "format 1 gives many distinct shader seeds (%d of 20000)" % seen.size())
	var p0 := gen.make_params(1234567)
	p0.format_version = 0
	_check(is_equal_approx(gen._shader_seed(p0), 5.67), "format 0 shader seed is seed % 1000 / 100")


func _palettes() -> void:
	for gen in PixelGenRegistry.all():
		var a := gen.random_colors(PixelGenSeedStream.new(99).derive("palette"))
		var b := gen.random_colors(PixelGenSeedStream.new(99).derive("palette"))
		var c := gen.random_colors(PixelGenSeedStream.new(100).derive("palette"))
		_check(a == b, "%s: same stream gives same palette" % gen.get_id())
		_check(a != c, "%s: different seeds give different palettes" % gen.get_id())
		_check(a.size() == gen.default_colors().size(), "%s: palette length" % gen.get_id())


func _params_round_trip() -> void:
	var gen := PixelGenRegistry.find(&"planet.lava_world")
	var p := gen.make_params(31337)
	p.colors = gen.random_colors(PixelGenSeedStream.new(31337).derive("palette"))
	p.overrides["Land/size"] = 7.5
	_check(p.format_version == PixelGenParams.CURRENT_FORMAT, "make_params uses the current format")
	var path := "user://unit_test_preset.tres"
	_check(ResourceSaver.save(p, path) == OK, "preset saves")
	var q := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenParams
	_check(q != null and q.format_version == p.format_version, "format_version survives save/load")
	_check(q != null and q.colors == p.colors and q.overrides == p.overrides and q.random_seed == p.random_seed,
		"preset survives save/load")
	_check(PixelGenParams.new().format_version == 0, "new params default to format 0 (old presets stay old)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _sheet_layouts() -> void:
	var ark := PixelGenSheetLayout.arkerion_planet()
	_check(ark.frame_count() == 150 and ark.sheet_size(Vector2i(100, 100)) == Vector2i(5000, 300), "Arkerion planet sheet is 5000x300")
	_check(ark.check(Vector2i(100, 100)).is_empty(), "Arkerion layout accepts square 100px frames")
	_check(ark.check(Vector2i(300, 300)).is_empty(), "Arkerion layout accepts 300px frames (rings)")
	_check(not ark.check(Vector2i(400, 400)).is_empty(), "sheets over 16384px are refused")
	var bad := PixelGenSheetLayout.arkerion_planet()
	bad.rows = 5
	_check(not bad.check(Vector2i(100, 100)).is_empty(), "Arkerion layout refuses 50x5 (gcd would misread it)")
	bad.rows = 3
	bad.margin = 2
	_check(not bad.check(Vector2i(100, 100)).is_empty(), "Arkerion layout refuses margins")
	var g := PixelGenSheetLayout.grid(3, 2, 2)
	_check(g.sheet_size(Vector2i(200, 200)) == Vector2i(608, 406), "grid sheet size with margin")
	_check(g.frame_position(4, Vector2i(200, 200)) == Vector2i(202 + 2, 200 + 4), "frame 4 sits at column 1, row 1")
	var asset := PixelGenAsset.new()
	asset.file_name = "planet_21"
	_check(asset.output_file() == "planet_21.png" and asset.preset_file() == "planet_21.png.pixelgen.tres", "asset file names")
	asset.kind = PixelGenAsset.Kind.GIF
	_check(asset.output_file() == "planet_21.gif", "GIF asset file name")


## These lists decide what every built-in galaxy looks like. If they change,
## galaxies made earlier from a seed come out different.
func _galaxy_styles() -> void:
	PixelGenRegistry.find(&"planet.star") # names created in an unusual order must not matter
	var golden := {
		"Galaxy A: Debris": ["no_atmosphere", "no_atmosphere", "no_atmosphere", "no_atmosphere", "lava_world", "no_atmosphere", "asteroid", "asteroid", "gas_giant_1", "lava_world"],
		"Galaxy B: Storms": ["gas_giant_1", "gas_giant_2", "terran_wet", "islands", "islands", "gas_giant_1", "terran_wet", "gas_giant_2", "gas_giant_2", "terran_wet"],
	}
	var styles := PixelGenRegistry.galaxy_styles()
	_check(styles.size() >= 4, "built-in galaxy styles found (%d)" % styles.size())
	for st in styles:
		if golden.has(st.display_name):
			var types := range(10).map(func(i): return String(st.planet_params(i).generator_id).get_slice(".", 1))
			_check(types == golden[st.display_name], "%s planet types: %s" % [st.display_name, types])
		for i in 10:
			var p := st.planet_params(i)
			_check(st.generator_ids().has(p.generator_id), "%s only uses its own planet types" % st.display_name)
	# Same style and seed -> same planet, including colours.
	var a := styles[0].planet_params(3)
	var b := (styles[0].duplicate(true) as PixelGenGalaxyStyle).planet_params(3)
	_check(a.random_seed == b.random_seed and a.colors == b.colors, "a copied style gives the same planets")
	# Weight 0 means never.
	var only := PixelGenGalaxyStyle.new()
	only.planet_types = {"planet.lava_world": 1.0, "planet.ice_world": 0.0}
	_check(range(30).all(func(i): return only.planet_params(i).generator_id == &"planet.lava_world"), "weight 0 is never picked")
	# Tint 0 keeps the colours; tint 1 puts the palette on the galaxy hue.
	var lava := PixelGenRegistry.find(&"planet.lava_world").default_colors()
	_check(PixelGenGalaxyStyle.themed_palette(lava, 0.6, 0.0) == lava, "tint 0 keeps the colours")
	var blue := PixelGenGalaxyStyle.themed_palette(lava, 0.6, 1.0)
	var sum := Vector2.ZERO
	for c in blue:
		sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * c.s * c.v
	_check(absf(wrapf(sum.angle() / TAU - 0.6, -0.5, 0.5)) < 0.02, "tint 1 centres the palette on the galaxy hue")
	# Value ranges only touch layers that already vary the value per seed.
	var storms: PixelGenGalaxyStyle = styles[1]
	for i in 10:
		var p := storms.planet_params(i)
		for key in p.overrides:
			_check(PixelGenRegistry.find(p.generator_id).seeded_values().has(key), "storm range only on seeded layers (%s)" % key)
			_check(p.overrides[key] >= 0.28 and p.overrides[key] <= 0.4, "storm cloud cover in range")
