@tool
extends VBoxContainer
## The PixelGen dock: pick a generator and seed, watch a live preview (drag on it
## to move the light), tune everything in the Inspector, and bake files straight
## into the project. Double-clicking a "*.pixelgen.tres" loads it back here.

enum Output { ARKERION_SHEET, GRID_SHEET, PNG, GIF }

const DEFAULT_FOLDER := "res://exports"

var generators: Array[PixelGenerator] = []
var gen: PixelGenerator
var params: PixelGenParams
var baker: PixelGenFrameBaker
var busy := false

var _preview_vp: SubViewport
var _preview_node: Node2D
var _preview_size := Vector2i.ZERO
var _preview_rect: TextureRect
var _type: OptionButton
var _seed: SpinBox
var _palette_follows: CheckBox
var _size: SpinBox
var _output: OptionButton
var _grid_row: HBoxContainer
var _cols: SpinBox
var _rows: SpinBox
var _folder: LineEdit
var _file_name: LineEdit
var _index: SpinBox
var _sprite_frames: CheckBox
var _count: SpinBox
var _bake_button: Button
var _batch_button: Button
var _cancel_button: Button
var _progress: ProgressBar
var _status: Label
var _folder_dialog: EditorFileDialog


func _ready() -> void:
	name = "PixelGen"
	generators = PixelGenRegistry.all()
	baker = PixelGenFrameBaker.new()
	add_child(baker)
	baker.progress.connect(func(done: int, total: int) -> void:
		_progress.max_value = total
		_progress.value = done)
	_build_ui()
	EditorInterface.get_inspector().property_edited.connect(_on_inspector_edited)
	_select_generator(0)


# --- UI --------------------------------------------------------------------

func _build_ui() -> void:
	add_theme_constant_override("separation", 4)

	_type = OptionButton.new()
	for g in generators:
		_type.add_item(g.get_display_name())
	_type.item_selected.connect(_select_generator)
	_add_row("Type", _type)

	_seed = SpinBox.new()
	_seed.max_value = 2147483647
	_seed.rounded = true
	_seed.value = 1000
	_seed.value_changed.connect(_on_seed_changed)
	var dice := Button.new()
	dice.text = "New"
	dice.tooltip_text = "Random seed"
	dice.pressed.connect(func() -> void: _seed.value = randi() % 2147483647)
	_add_row("Seed", _hbox([_seed, dice]))

	_palette_follows = CheckBox.new()
	_palette_follows.text = "Palette from seed"
	_palette_follows.button_pressed = true
	_palette_follows.tooltip_text = "Each seed picks its own palette, so one number gives the whole planet."
	_palette_follows.toggled.connect(func(_on: bool) -> void: _on_seed_changed(_seed.value))
	var new_palette := Button.new()
	new_palette.text = "Shuffle"
	new_palette.tooltip_text = "A random palette that doesn't follow the seed"
	new_palette.pressed.connect(func() -> void:
		_palette_follows.set_pressed_no_signal(false)
		params.colors = gen.random_colors()
		_refresh_preview())
	var default_palette := Button.new()
	default_palette.text = "Default"
	default_palette.tooltip_text = "The generator's original colours"
	default_palette.pressed.connect(func() -> void:
		_palette_follows.set_pressed_no_signal(false)
		params.colors = gen.default_colors()
		_refresh_preview())
	_add_row("Colours", _hbox([_palette_follows, new_palette, default_palette]))

	_size = SpinBox.new()
	_size.min_value = 12
	_size.max_value = 1000
	_size.value = 100
	_size.suffix = "px"
	_size.value_changed.connect(func(v: float) -> void:
		params.size_px = int(v)
		_refresh_preview())
	_add_row("Size", _size)

	var frame := PanelContainer.new()
	_preview_vp = SubViewport.new()
	_preview_vp.transparent_bg = true
	_preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_preview_vp)
	_preview_rect = TextureRect.new()
	_preview_rect.texture = _preview_vp.get_texture()
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_rect.custom_minimum_size = Vector2(0, 220)
	_preview_rect.tooltip_text = "Drag to move the light"
	_preview_rect.gui_input.connect(_on_preview_input)
	frame.add_child(_preview_rect)
	add_child(frame)

	var tune := Button.new()
	tune.text = "Tune in Inspector"
	tune.tooltip_text = "Edit every setting of this generator (light, rotation, layers, shader values)"
	tune.pressed.connect(func() -> void: EditorInterface.inspect_object(params))
	add_child(tune)

	add_child(HSeparator.new())

	_output = OptionButton.new()
	_output.add_item("Arkerion planet sheet (50×3)", Output.ARKERION_SHEET)
	_output.add_item("Sprite sheet (grid)", Output.GRID_SHEET)
	_output.add_item("PNG (first frame)", Output.PNG)
	_output.add_item("GIF", Output.GIF)
	_output.item_selected.connect(func(_i: int) -> void: _grid_row.visible = _output.get_selected_id() == Output.GRID_SHEET)
	_add_row("Output", _output)

	_cols = SpinBox.new()
	_cols.min_value = 1
	_cols.max_value = 200
	_cols.value = 10
	_rows = SpinBox.new()
	_rows.min_value = 1
	_rows.max_value = 200
	_rows.value = 6
	_grid_row = _add_row("Grid", _hbox([_cols, _label("×"), _rows]))
	_grid_row.visible = false

	_folder = LineEdit.new()
	_folder.text = DEFAULT_FOLDER
	var browse := Button.new()
	browse.text = "…"
	browse.pressed.connect(_browse_folder)
	_add_row("Folder", _hbox([_folder, browse]))

	_file_name = LineEdit.new()
	_file_name.text = "planet_{n}"
	_file_name.tooltip_text = "File name without extension. {n} = number, {seed}, {type}"
	_index = SpinBox.new()
	_index.max_value = 100000
	_index.value = 21
	_index.tooltip_text = "{n} for this bake (and the first {n} of a batch)"
	_add_row("Name", _hbox([_file_name, _label("n ="), _index]))

	_sprite_frames = CheckBox.new()
	_sprite_frames.text = "Also write SpriteFrames (sheets in res://)"
	add_child(_sprite_frames)

	_bake_button = Button.new()
	_bake_button.text = "Bake"
	_bake_button.tooltip_text = "Write this planet with the current settings"
	_bake_button.pressed.connect(bake)
	_count = SpinBox.new()
	_count.min_value = 1
	_count.max_value = 500
	_count.value = 10
	_batch_button = Button.new()
	_batch_button.text = "Bake batch"
	_batch_button.tooltip_text = "Write this many, from consecutive seeds starting at Seed, keeping all other settings. Bad seeds (e.g. tiny asteroids) are skipped."
	_batch_button.pressed.connect(bake_batch)
	add_child(_bake_button)
	_add_row("Batch", _hbox([_count, _batch_button]))

	_progress = ProgressBar.new()
	_progress.visible = false
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_button = Button.new()
	_cancel_button.text = "Cancel"
	_cancel_button.visible = false
	_cancel_button.pressed.connect(func() -> void: baker.cancel())
	add_child(_hbox([_progress, _cancel_button]))

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Pick a type and seed, then Bake."
	add_child(_status)

	_folder_dialog = EditorFileDialog.new()
	_folder_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_folder_dialog.dir_selected.connect(func(d: String) -> void: _folder.text = d)
	add_child(_folder_dialog)


func _add_row(text: String, control: Control) -> HBoxContainer:
	var label := _label(text)
	label.custom_minimum_size.x = 58
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := _hbox([label, control])
	add_child(row)
	return row


func _hbox(controls: Array) -> HBoxContainer:
	var box := HBoxContainer.new()
	for c in controls:
		box.add_child(c)
	if not controls.is_empty() and (controls[0] is LineEdit or controls[0] is SpinBox or controls[0] is ProgressBar):
		controls[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _browse_folder() -> void:
	_folder_dialog.current_dir = _folder.text
	_folder_dialog.popup_file_dialog()


# --- Generator, seed, preview ------------------------------------------------

func _select_generator(index: int) -> void:
	_type.select(index)
	gen = generators[index]
	_set_params(gen.make_params(int(_seed.value)))
	params.size_px = int(_size.value)
	if _palette_follows.button_pressed:
		params.colors = _seed_palette(params.random_seed)
	_refresh_preview()


func _set_params(p: PixelGenParams) -> void:
	var was_inspected := params != null and EditorInterface.get_inspector().get_edited_object() == params
	if params and params.changed.is_connected(_refresh_preview):
		params.changed.disconnect(_refresh_preview)
	params = p
	params.changed.connect(_refresh_preview)
	if was_inspected:
		EditorInterface.inspect_object(params)


func _seed_palette(random_seed: int) -> PackedColorArray:
	return gen.random_colors(PixelGenSeedStream.new(random_seed).derive("palette"))


func _on_seed_changed(value: float) -> void:
	params.random_seed = int(value)
	if _palette_follows.button_pressed:
		params.colors = _seed_palette(params.random_seed)
	params.notify_property_list_changed()
	_refresh_preview()


func _on_inspector_edited(_property: String) -> void:
	if EditorInterface.get_inspector().get_edited_object() == params:
		_seed.set_value_no_signal(params.random_seed)
		_size.set_value_no_signal(params.size_px)
		_refresh_preview()


func _refresh_preview() -> void:
	if gen == null or params == null:
		return
	var frame := gen.frame_size(params)
	if _preview_node == null or frame != _preview_size or _preview_node.get_meta(&"gen") != gen:
		if _preview_node:
			_preview_node.queue_free()
		_preview_size = frame
		_preview_vp.size = frame
		_preview_node = gen.create_node(params)
		_preview_node.set_meta(&"gen", gen)
		_preview_vp.add_child(_preview_node)
	else:
		gen.apply(_preview_node, params)
	_preview_node.position = gen.frame_origin(params)


func _on_preview_input(event: InputEvent) -> void:
	var dragging: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if not dragging:
		return
	var side: float = min(_preview_rect.size.x, _preview_rect.size.y)
	var offset := (_preview_rect.size - Vector2(side, side)) * 0.5
	params.custom_light = true
	params.light = ((event.position - offset) / side).clamp(Vector2.ZERO, Vector2.ONE)
	_refresh_preview()


# --- Baking --------------------------------------------------------------------

func _type_name() -> String:
	return String(gen.get_id()).get_slice(".", 1)


func _make_asset(p: PixelGenParams, file_name: String) -> PixelGenAsset:
	var asset := PixelGenAsset.new()
	asset.params = p
	asset.file_name = file_name
	asset.sprite_frames = _sprite_frames.button_pressed
	match _output.get_selected_id():
		Output.ARKERION_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.arkerion_planet()
		Output.GRID_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.grid(int(_cols.value), int(_rows.value))
		Output.PNG:
			asset.kind = PixelGenAsset.Kind.PNG
		Output.GIF:
			asset.kind = PixelGenAsset.Kind.GIF
	return asset


## Bakes the current planet. Returns the files written.
func bake() -> PackedStringArray:
	if busy:
		return PackedStringArray()
	var file_name := _file_name.text.format({"n": int(_index.value), "seed": params.random_seed, "type": _type_name()})
	var asset := _make_asset(params.duplicate(true), file_name)
	_set_busy(true, "Baking %s…" % asset.output_file())
	var result := await PixelGenExporter.render(baker, asset)
	var files := PackedStringArray()
	if result.has("error"):
		_status.text = "Not baked: " + result.error
	elif result.is_empty():
		_status.text = "Cancelled."
	else:
		files = PixelGenExporter.save(asset, result, _folder.text)
		_status.text = "Wrote %s" % ", ".join(Array(files).map(func(f: String) -> String: return f.get_file()))
	_set_busy(false)
	_files_written(files)
	return files


## Bakes Count planets from consecutive seeds with the current settings.
func bake_batch() -> Array[Dictionary]:
	if busy:
		return []
	var template := _make_asset(params.duplicate(true), "")
	var count := int(_count.value)
	_set_busy(true, "Baking %d…" % count)
	var results := await PixelGenExporter.batch(baker, [gen.get_id()], template, _folder.text,
		int(_seed.value), count, _file_name.text, int(_index.value), _palette_follows.button_pressed)
	var files := PackedStringArray()
	var skipped := 0
	for r in results:
		files.append_array(r.files)
		skipped += r.skipped.size()
	_status.text = "Wrote %d of %d to %s%s." % [results.filter(func(r): return not r.files.is_empty()).size(), count,
		_folder.text, (" (skipped %d bad seeds)" % skipped) if skipped else ""]
	if not results.is_empty():
		# Continue after the last seed used, so the next batch doesn't repeat.
		_seed.set_value_no_signal(results[-1].seed + 1)
		_index.value += results.size()
	_set_busy(false)
	_files_written(files)
	return results


func _set_busy(on: bool, message := "") -> void:
	busy = on
	_bake_button.disabled = on
	_batch_button.disabled = on
	_progress.visible = on
	_cancel_button.visible = on
	_progress.value = 0
	if on:
		_status.text = message


func _files_written(files: PackedStringArray) -> void:
	if files.is_empty() or not files[0].begins_with("res://"):
		return
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.select_file(files[0])


# --- Loading a saved asset -------------------------------------------------------

## Loads a "*.pixelgen.tres" so it can be tweaked and baked again (same folder and name).
func load_asset(asset: PixelGenAsset) -> void:
	var index := generators.find(PixelGenRegistry.find(asset.params.generator_id))
	if index < 0:
		_status.text = "Unknown generator '%s'." % asset.params.generator_id
		return
	_type.select(index)
	gen = generators[index]
	_set_params(asset.params.duplicate(true))
	_seed.set_value_no_signal(params.random_seed)
	_size.set_value_no_signal(params.size_px)
	_palette_follows.set_pressed_no_signal(false)
	match asset.kind:
		PixelGenAsset.Kind.PNG:
			_output.select(_output.get_item_index(Output.PNG))
		PixelGenAsset.Kind.GIF:
			_output.select(_output.get_item_index(Output.GIF))
		PixelGenAsset.Kind.SHEET:
			if asset.layout.arkerion_compatible:
				_output.select(_output.get_item_index(Output.ARKERION_SHEET))
			else:
				_output.select(_output.get_item_index(Output.GRID_SHEET))
				_cols.value = asset.layout.columns
				_rows.value = asset.layout.rows
	_grid_row.visible = _output.get_selected_id() == Output.GRID_SHEET
	_sprite_frames.button_pressed = asset.sprite_frames
	if not asset.resource_path.is_empty():
		_folder.text = asset.resource_path.get_base_dir()
	_file_name.text = asset.file_name
	_refresh_preview()
	_status.text = "Loaded %s. Change anything, then Bake to replace it." % asset.output_file()
