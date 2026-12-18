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
