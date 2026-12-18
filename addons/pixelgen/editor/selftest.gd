@tool
extends Node
## Drives the PixelGen dock inside the real editor, writes a report to
## user://pixelgen_selftest.txt (plus a screenshot) and closes the editor.
## Run it with the plugin enabled:
##   Godot -e --path . -- --pixelgen-selftest
## It bakes into res://exports/_pixelgen_selftest and deletes that folder again.

const OUT := "res://exports/_pixelgen_selftest"
const REFERENCE := "res://tools/reference/TerranWet_1234567_0p0_f1.png"

var plugin: EditorPlugin
var _lines := PackedStringArray()
var _fails := 0


func _check(ok: bool, what: String) -> void:
	_lines.append(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func run() -> void:
	var dock = plugin.panel
	var fs := EditorInterface.get_resource_filesystem()
	for i in 60:
		await get_tree().process_frame
	while fs.is_scanning():
		await get_tree().process_frame
	_remove_dir(OUT)

	# 1. The dock is there and the preview animates inside the editor.
	_check(dock.is_inside_tree(), "dock was added to the editor")
	if plugin._dock and plugin._dock.has_method("make_visible"):
		plugin._dock.call("make_visible")
	await get_tree().process_frame
	_check(dock.is_visible_in_tree(), "dock can be brought to the front")
	_check(dock.generators.size() >= 12, "dock lists %d generators" % dock.generators.size())
	var t0: float = dock._preview_node.time
	var frames0 := Engine.get_frames_drawn()
	await get_tree().create_timer(1.0).timeout
	_check(dock._preview_node.time > t0 + 0.5, "preview animates (%.2f s of animation in 1 s)" % (dock._preview_node.time - t0))
	_check(Engine.get_frames_drawn() - frames0 > 10, "editor kept drawing (%d frames in 1 s)" % (Engine.get_frames_drawn() - frames0))

	# 2. Bake an Arkerion sheet of Terran Wet, seed 1234567, palette from seed.
	dock._select_generator(0)
	dock._seed.value = 1234567
	dock._output.select(dock._output.get_item_index(dock.Output.ARKERION_SHEET))
	dock._folder.text = OUT
	dock._file_name.text = "planet_{n}"
	dock._index.value = 21
	dock._sprite_frames.button_pressed = true
	var files: PackedStringArray = await dock.bake()
	_check(files.size() == 3, "bake wrote sheet, preset and SpriteFrames: %s" % [Array(files).map(func(f): return f.get_file())])
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(OUT.path_join("planet_21.png")))
	_check(sheet != null and sheet.get_size() == Vector2i(5000, 300), "sheet is 5000x300")
	if sheet and FileAccess.file_exists(REFERENCE):
		var first := sheet.get_region(Rect2i(0, 0, 100, 100))
		var ref := Image.load_from_file(ProjectSettings.globalize_path(REFERENCE))
		ref.convert(Image.FORMAT_RGBA8)
		_check(first.get_data() == ref.get_data(), "frame 0 baked in the editor == runtime reference render")

	# 3. Batch: 3 asteroids from seed 5003 (5003 is too small and gets skipped).
	dock._select_generator(dock.generators.find(PixelGenRegistry.find(&"planet.asteroid")))
	dock._seed.value = 5003
	dock._output.select(dock._output.get_item_index(dock.Output.PNG))
	dock._file_name.text = "asteroid_{seed}"
	dock._count.value = 3
	var results: Array = await dock.bake_batch()
	_check(results.size() == 3 and results.all(func(r): return not r.files.is_empty()), "batch wrote 3 asteroids")
	_check(results.size() > 0 and Array(results[0].skipped) == [5003], "batch skipped seed 5003: %s" % [results.map(func(r): return [r.seed, Array(r.skipped)])])
	_check(int(dock._seed.value) == results[-1].seed + 1, "seed moved on after the batch")

	# 4. Opening a saved preset loads it back into the dock.
	while fs.is_scanning():
		await get_tree().process_frame
	var asset := load(OUT.path_join("planet_21.png.pixelgen.tres")) as PixelGenAsset
	plugin._edit(asset)
	_check(dock.params.random_seed == 1234567 and dock._file_name.text == "planet_21" and dock._folder.text == OUT,
		"opening planet_21.png.pixelgen.tres loads it into the dock")

	# 5. Tuning in the Inspector reaches the preview.
	EditorInterface.inspect_object(dock.params)
	_check(EditorInterface.get_inspector().get_edited_object() == dock.params, "Tune in Inspector shows the params")
	dock.params.set("tuning/Land/river_cutoff", 0.9)
	_check(dock._preview_node.get_layer_material("Land").get_shader_parameter("river_cutoff") == 0.9,
		"Inspector tuning updates the preview")
	dock.params.set("tuning/Land/river_cutoff", dock.params.property_get_revert("tuning/Land/river_cutoff"))

	# 6. Screenshot of the editor, then clean up and quit.
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("user://pixelgen_dock.png")
	# Finish importing what we baked before deleting it, or the editor reports
	# missing files from its import queue.
	while fs.is_scanning():
		await get_tree().process_frame
	var pngs := PackedStringArray()
	for f in DirAccess.get_files_at(OUT):
		if f.ends_with(".png"):
			pngs.append(OUT.path_join(f))
	fs.reimport_files(pngs)
	await get_tree().process_frame
	_remove_dir(OUT)
	# Rescan and wait for it to really start and finish, so the editor doesn't
	# quit with the deleted files still in its cache.
	fs.scan()
	for i in 10:
		await get_tree().process_frame
	while fs.is_scanning():
		await get_tree().process_frame
	_lines.append("pixelgen_selftest: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	var f := FileAccess.open("user://pixelgen_selftest.txt", FileAccess.WRITE)
	f.store_string("\n".join(_lines) + "\n")
	f.close()
	print("\n".join(_lines))
	get_tree().quit(1 if _fails else 0)


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
