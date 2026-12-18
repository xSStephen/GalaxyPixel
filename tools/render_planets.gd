extends SceneTree
## Renders every generator in PixelGenRegistry with fixed seeds to PNG, and optionally compares
## the result against a reference folder. Used as a regression check when
## upgrading Godot or touching shaders.
##
## Needs a real renderer (not --headless):
##   Godot --path . --script res://tools/render_planets.gd -- --out=/abs/dir [--compare=/abs/path/to/tools/reference]
## Also encodes a small GIF with the bundled gdgifexporter as a smoke test.
## Exit code: 0 = rendered (and matched, if comparing), 1 = mismatch or error.

const SEEDS := [1234567, 42424242]
const TIMES := [0.0, 0.37]
const PIXELS := 100
## 0 = PixelPlanets seeding (file names without suffix), 1 = seed streams ("_f1").
const FORMATS := [0, 1]


func _initialize() -> void:
	_run.call_deferred()


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else ""
	return out


func _run() -> void:
	var args := _args()
	var out_dir: String = args.get("out", "")
	if out_dir.is_empty():
		push_error("render_planets: pass -- --out=/absolute/dir")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)

	var baker := PixelGenFrameBaker.new()
	root.add_child(baker)

	var written: Array[String] = []
	for format in FORMATS:
		for gen in PixelGenRegistry.all():
			# File names predate the add-on: "planet.gas_giant_1" -> "GasGiant1".
			var file_prefix := String(gen.get_id()).trim_prefix("planet.").to_pascal_case()
			for sd in SEEDS:
				var params := gen.make_params(sd)
				params.size_px = PIXELS
				params.format_version = format
				if format >= 1:
					# The whole planet from the seed, palette included.
					params.colors = gen.random_colors(PixelGenSeedStream.new(sd).derive("palette"))
				var images := await baker.bake(gen, params, PackedFloat64Array(TIMES))
				for i in TIMES.size():
					var suffix := "" if format == 0 else "_f%d" % format
					var file := "%s_%d_%s%s.png" % [file_prefix, sd, str(TIMES[i]).replace(".", "p"), suffix]
					images[i].save_png(out_dir.path_join(file))
					written.append(file)

	print("render_planets: wrote %d images to %s" % [written.size(), out_dir])

	var code := 0 if _gif_smoke_test(out_dir.path_join(written[0])) else 1
	var ref_dir: String = args.get("compare", "")
	if code == 0 and not ref_dir.is_empty():
		code = _compare(out_dir, ref_dir, written)
	quit(code)


## Encodes a 2-frame GIF with the bundled gdgifexporter, the same way the GUI does.
func _gif_smoke_test(png_path: String) -> bool:
	var GIFExporter = load("res://addons/gdgifexporter/exporter.gd")
	var MedianCut = load("res://addons/gdgifexporter/quantization/median_cut.gd")
	var img := Image.load_from_file(png_path)
	img.convert(Image.FORMAT_RGBA8)
	var exporter = GIFExporter.new(img.get_width(), img.get_height())
	exporter.add_frame(img, 0.1, MedianCut)
	exporter.add_frame(img, 0.1, MedianCut)
	var data: PackedByteArray = exporter.export_file_data()
	var ok := data.size() > 100 and data.slice(0, 6).get_string_from_ascii() == "GIF89a" and data[-1] == 0x3b
	print("render_planets: GIF smoke test %s (%d bytes)" % ["passed" if ok else "FAILED", data.size()])
	return ok


func _compare(out_dir: String, ref_dir: String, files: Array[String]) -> int:
	var failed := 0
	for f in files:
		if not FileAccess.file_exists(ref_dir.path_join(f)):
			print("DIFF  %s (no reference image)" % f)
			failed += 1
			continue
		var a := Image.load_from_file(out_dir.path_join(f))
		var b := Image.load_from_file(ref_dir.path_join(f))
		if a == null or b == null or a.get_size() != b.get_size():
			print("DIFF  %s (missing or size mismatch)" % f)
			failed += 1
			continue
		a.convert(Image.FORMAT_RGBA8)
		b.convert(Image.FORMAT_RGBA8)
		var diff_px := 0
		var max_delta := 0.0
		for y in a.get_height():
			for x in a.get_width():
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				var d: float = max(abs(ca.r - cb.r), abs(ca.g - cb.g), abs(ca.b - cb.b), abs(ca.a - cb.a))
				if d > 1.5 / 255.0:
					diff_px += 1
				max_delta = max(max_delta, d)
		if diff_px > 0:
			failed += 1
			print("DIFF  %s  %d px differ, max channel delta %d/255" % [f, diff_px, roundi(max_delta * 255.0)])
	print("render_planets: %d/%d match reference" % [files.size() - failed, files.size()])
	return 1 if failed > 0 else 0
