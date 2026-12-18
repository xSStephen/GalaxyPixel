extends SceneTree
## Drives the real GUI: every generator, every control, the live preview against
## tools/reference, and PNG / GIF / sprite-sheet exports (into user://test_exports,
## which it empties first). Needs a real renderer (not --headless):
##   Godot --path . --script res://tools/gui_smoke.gd -- /abs/path/to/tools/reference
## Exit code: 0 = all checks passed.
const TEST_EXPORTS := "user://test_exports"
var fails := 0
func _initialize(): _go.call_deferred()
func check(cond: bool, what: String):
	if not cond:
		fails += 1
		print("FAIL ", what)
func _compare_preview(gui, ref_path: String, what: String) -> void:
	gui.gen.set_loop_time(gui.planet_node, 0.37)
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var a: Image = gui.viewport.get_texture().get_image()
	var b := Image.load_from_file(ref_path)
	a.convert(Image.FORMAT_RGBA8); b.convert(Image.FORMAT_RGBA8)
	check(a.get_size() == b.get_size() and a.get_data() == b.get_data(), what)

func _go():
	var ref_dir: String = OS.get_cmdline_user_args()[0]
	var gui = load("res://GUI/GUI.tscn").instantiate()
	root.add_child(gui)
	gui.reveal_exports = false
	gui.export_dir = TEST_EXPORTS
	for i in 5: await process_frame
	for idx in gui.generators.size():
		gui._on_OptionButton_item_selected(idx)
		gui._make_from_seed(1234567)
		for i in 3: await process_frame
		var g = gui.gen
		var name := String(g.get_id()).trim_prefix("planet.").to_pascal_case()
		check(gui.viewport_planet.get_child_count() >= 1, name + " node added")
		check(gui.colorholder.get_child_count() == g.default_colors().size(), name + " colour buttons")
		check(gui.layeroptions.get_popup().item_count == g.layer_names().size(), name + " layer menu")
		check(gui.params.format_version == PixelGenParams.CURRENT_FORMAT, name + " app uses the current format")
		# The preview must equal the reference renders: format 0 with default colours,
		# and format 1 with the palette from the seed.
		gui.params.format_version = 0
		gui._apply()
		await _compare_preview(gui, ref_dir.path_join("%s_1234567_0p37.png" % name), name + " preview == format 0 reference")
		gui.params.format_version = 1
		gui._set_colors(g.random_colors(PixelGenSeedStream.new(1234567).derive("palette")))
		await _compare_preview(gui, ref_dir.path_join("%s_1234567_0p37_f1.png" % name), name + " preview == format 1 reference")
		g.set_live(gui.planet_node, true)
		# Exercise every control.
		gui._on_RandomizeColors_pressed()
		check(gui.params.colors.size() == g.default_colors().size(), name + " random palette length")
		gui._on_ResetColors_pressed()
		gui._on_layer_selected(0); gui._on_layer_selected(0)
		check(gui.params.hidden_layers.is_empty(), name + " layer toggle")
		gui._on_SliderRotation_value_changed(1.0)
		gui.params.custom_light = true; gui.params.light = Vector2(0.2, 0.7); gui._apply()
		gui._on_ShouldDither_pressed(); gui._on_ShouldDither_pressed()
		gui._on_InputPixels_text_changed("64")
		for i in 2: await process_frame
		check(gui.viewport.size == g.frame_size(gui.params), name + " resize")
		gui._on_InputPixels_text_changed("100")
		gui._on_import_colors_set(g.default_colors())
		for i in 2: await process_frame
	# Exports on the last planet (Star: 2x canvas) and on Gas giant 2 (3x).
	DirAccess.make_dir_recursive_absolute(TEST_EXPORTS)
	for f in DirAccess.get_files_at(TEST_EXPORTS): DirAccess.remove_absolute(TEST_EXPORTS.path_join(f))
	var bar := ProgressBar.new(); gui.add_child(bar)
	await gui.export_spritesheet(Vector2(3, 2), bar, 2.0)
	check(bar.value == 6 and bar.max_value == 6, "sheet progress reached 6/6")
	await gui.export_gif(4, 0.05, bar)
	await gui._on_ExportPNG_pressed()
	gui._on_OptionButton_item_selected(5)
	for i in 3: await process_frame
	await gui.export_spritesheet(Vector2(2, 1), bar, 0.0)
	var expected := {
		"Star - 1234567 - spritesheet.png": Vector2i(608, 406),
		"Star - 1234567.png": Vector2i(200, 200),
		"Gas giant 2 - 1234567 - spritesheet.png": Vector2i(600, 300),
	}
	for f in expected:
		var img := Image.load_from_file(TEST_EXPORTS.path_join(f))
		check(img != null and img.get_size() == expected[f], "%s is %s" % [f, expected[f]])
		check(FileAccess.file_exists(TEST_EXPORTS.path_join(f + ".pixelgen.tres")), f + " has a preset")
	var gif := FileAccess.get_file_as_bytes(TEST_EXPORTS.path_join("Star - 1234567.gif"))
	check(gif.size() > 100 and gif.slice(0, 6).get_string_from_ascii() == "GIF89a", "GIF written")
	check(FileAccess.file_exists(TEST_EXPORTS.path_join("Star - 1234567.gif.pixelgen.tres")), "GIF has a preset")
	# Every export must come back identical when re-baked from its preset.
	var before := {}
	for f in expected:
		before[f] = Image.load_from_file(TEST_EXPORTS.path_join(f)).get_data()
	var report := await PixelGenExporter.rebake_folder(gui.baker, TEST_EXPORTS)
	check(report.size() == 4 and not "\n".join(report).contains("FAIL"), "re-bake: %s" % [report])
	for f in expected:
		check(Image.load_from_file(TEST_EXPORTS.path_join(f)).get_data() == before[f], f + " identical after re-bake")
	print("gui_smoke: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
