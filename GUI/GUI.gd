extends Control

@onready var viewport = $PlanetViewport
@onready var viewport_planet = $PlanetViewport/PlanetHolder
@onready var viewport_holder = $HBoxContainer/PlanetHolder
@onready var viewport_tex = $HBoxContainer/PlanetHolder/ViewportTexture
@onready var seedtext = $HBoxContainer/Settings/VBoxContainer/Seed/SeedText
@onready var optionbutton = $HBoxContainer/Settings/VBoxContainer/OptionButton
@onready var colorholder = $HBoxContainer/Settings/VBoxContainer/ColorButtonHolder
@onready var picker = $Panel/ColorPicker
@onready var random_colors = $HBoxContainer/Settings/VBoxContainer/HBoxContainer/RandomizeColors
@onready var dither_button = $HBoxContainer/Settings/VBoxContainer/HBoxContainer2/ShouldDither
@onready var layeroptions = $HBoxContainer/Settings/VBoxContainer/LayerOptions

@onready var colorbutton_scene = preload("res://GUI/ColorPickerButton.tscn")

## Every generator the app can show (see PixelGenRegistry).
var generators: Array[PixelGenerator] = []
## The generator and params currently shown; the preview node lives in viewport_planet.
var gen: PixelGenerator
var params: PixelGenParams
var planet_node: Node2D
## Renders every export off-screen, independent of the preview.
var baker: PixelGenFrameBaker
var _progressbar = null

var pixels = 100.0
var sd = 0
var colors = PackedColorArray()
var should_dither = true
var chosen_type = "Terran Wet"

func _ready():
	generators = PixelGenRegistry.all()
	baker = PixelGenFrameBaker.new()
	add_child(baker)
	baker.progress.connect(_on_bake_progress)
	for g in generators:
		optionbutton.add_item(g.get_display_name())
	layeroptions.get_popup().connect("id_pressed", Callable(self, "_on_layer_selected"))
	$ImportExportPopup.connect("set_colors", Callable(self, "_on_import_colors_set"))

	randomize()
	sd = randi()
	seed(sd)
	seedtext.text = str(sd)
	_create_new_planet(generators[0])


func _on_OptionButton_item_selected(index):
	_create_new_planet(generators[index])
	_close_picker()

## Pushes the current params into the preview node.
func _apply():
	gen.apply(planet_node, params)

func _on_SliderRotation_value_changed(value):
	params.custom_rotation = true
	params.rotation = value
	_apply()

func _on_LineEdit_text_changed(new_text):
	call_deferred("_make_from_seed", int(new_text))

func _make_from_seed(new_seed):
	sd = new_seed
	seed(sd)
	params.random_seed = sd
	_apply()

func _create_new_planet(generator: PixelGenerator):
	for c in viewport_planet.get_children():
		c.queue_free()

	gen = generator
	chosen_type = gen.get_display_name()
	seed(sd)
	params = gen.make_params(sd)
	params.size_px = int(pixels)
	params.dither = should_dither
	planet_node = gen.create_node(params)
	planet_node.position = gen.frame_origin(params)
	viewport_planet.add_child(planet_node)

	colors = gen.default_colors()
	_make_color_buttons()

	_make_layer_selection()

	await get_tree().process_frame
	viewport.size = gen.frame_size(params)

	# some hardcoded values that look good in the GUI
	match gen.preview_zoom():
		1.0:
			viewport_tex.position = Vector2(50,50)
			viewport_tex.size = Vector2(200,200)
			set_planet_holder_margin(46)
		2.0:
			viewport_tex.position = Vector2(25,25)
			viewport_tex.size = Vector2(250,250)
			set_planet_holder_margin(0)
		2.5:
			viewport_tex.position = Vector2(0,0)
			viewport_tex.size = Vector2(300,300)
			set_planet_holder_margin(0)

func set_planet_holder_margin(margin_value):
	$HBoxContainer/PlanetHolder.add_theme_constant_override("margin_top", margin_value)
	$HBoxContainer/PlanetHolder.add_theme_constant_override("margin_bottom", margin_value)
	$HBoxContainer/PlanetHolder.add_theme_constant_override("margin_left", margin_value)
	$HBoxContainer/PlanetHolder.add_theme_constant_override("margin_right", margin_value)

func _on_layer_selected(id):
	var layer_name = gen.layer_names()[id]
	if params.hidden_layers.has(layer_name):
		params.hidden_layers.remove_at(params.hidden_layers.find(layer_name))
	else:
		params.hidden_layers.append(layer_name)
	_apply()
	_make_layer_selection()

func _make_layer_selection():
	layeroptions.get_popup().clear()
	var i = 0
	for layer_name in gen.layer_names():
		layeroptions.get_popup().add_check_item(layer_name)
		layeroptions.get_popup().set_item_checked(i, not params.hidden_layers.has(layer_name))
		i+=1

func _make_color_buttons():
	for b in colorholder.get_children():
		b.queue_free()
	
	for i in colors.size():
		var b = colorbutton_scene.instantiate()
		b.set_color(colors[i])
		b.set_index(i)
		b.connect("color_picked", Callable(self, "_on_colorbutton_color_picked"))
		b.connect("on_selected", Callable(self, "_on_colorbutton_pressed"))
		picker.connect("color_changed", Callable(b, "_on_picker_color_changed"))
		
		colorholder.add_child(b)

func _on_colorbutton_pressed(button):
	for b in colorholder.get_children():
		b.is_active = false
	button.is_active = true
	$Panel.visible = true
	picker.color = button.own_color

func _on_colorbutton_color_picked(color, index):
	colors[index] = color
	_set_colors(colors)

func _set_colors(new_colors: PackedColorArray):
	colors = new_colors
	params.colors = colors
	_apply()
	for i in colorholder.get_child_count():
		if i < colors.size():
			colorholder.get_child(i).set_color(colors[i])

func _seed_random():
	randomize()
	sd = randi()
	seed(sd)
	seedtext.text = str(sd)
	params.random_seed = sd
	_apply()

func _on_Button_pressed():
	_seed_random()

# --- Exports ----------------------------------------------------------------
# Exports render through the core (PixelGenExporter), so they match the saved
# preset exactly. Desktop: written to export_dir together with a
# "<file>.pixelgen.tres" preset that can re-bake them. Web: downloaded.

var export_dir = "user://exports"
## Open the export folder after each export (tests turn this off and use their own folder).
var reveal_exports = true

## A snapshot of what's on screen, to export.
func _make_asset(kind: PixelGenAsset.Kind, file_name: String) -> PixelGenAsset:
	var asset := PixelGenAsset.new()
	asset.params = params.duplicate(true)
	asset.kind = kind
	asset.file_name = file_name
	return asset

func _on_bake_progress(done: int, total: int):
	if _progressbar:
		_progressbar.max_value = total
		_progressbar.value = done

## Returns false if the export was cancelled or failed.
func _export(asset: PixelGenAsset, progressbar = null) -> bool:
	_progressbar = progressbar
	var result = await PixelGenExporter.render(baker, asset)
	_progressbar = null
	if result.is_empty():
		return false
	if result.has("error"):
		push_error("Export failed: " + result.error)
		return false
	if OS.has_feature("web"):
		var bytes = result.gif if result.has("gif") else result.image.save_png_to_buffer()
		JavaScriptBridge.download_buffer(bytes, asset.output_file(), "image/gif" if result.has("gif") else "image/png")
		return true
	var files = PixelGenExporter.save(asset, result, export_dir)
	if files.is_empty():
		return false
	var full_path = ProjectSettings.globalize_path(files[0])
	print("Exported ", full_path)
	if reveal_exports:
		OS.shell_show_in_file_manager(full_path)
	return true

## Exports the first frame of the loop (t = 0), so it matches its preset.
func _on_ExportPNG_pressed():
	await _export(_make_asset(PixelGenAsset.Kind.PNG, chosen_type + " - " + str(sd)))

func export_spritesheet(sheet_size, progressbar, pixel_margin = 0.0):
	var asset = _make_asset(PixelGenAsset.Kind.SHEET, chosen_type + " - " + str(sd) + " - spritesheet")
	asset.layout = PixelGenSheetLayout.grid(int(sheet_size.x), int(sheet_size.y), int(pixel_margin))
	await _export(asset, progressbar)
	$Popup.visible = false

func _on_ExportSpriteSheet_pressed():
	$Panel.visible = false
	$Popup.visible = true
	$Popup.set_pixels(gen.frame_size(params).x)

func _on_PickerExit_pressed():
	_close_picker()

func _close_picker():
	$Panel.visible = false
	for b in colorholder.get_children():
		b.is_active = false


func _on_RandomizeColors_pressed():
	_set_colors(gen.random_colors())

func _on_ResetColors_pressed():
	_set_colors(gen.default_colors())

func _on_ShouldDither_pressed():
	should_dither = !should_dither
	if should_dither:
		dither_button.text = "On"
	else:
		dither_button.text = "Off"
	params.dither = should_dither
	_apply()

func _on_ExportGIF_pressed():
	$GifPopup.visible = true

func export_gif(frames, frame_delay, progressbar):
	var asset = _make_asset(PixelGenAsset.Kind.GIF, chosen_type + " - " + str(sd))
	asset.gif_frames = int(frames)
	asset.gif_frame_delay = frame_delay
	await _export(asset, progressbar)
	progressbar.value = 0
	$GifPopup.visible = false
	progressbar.visible = false

func _on_GifPopup_cancel_gif():
	baker.cancel()

func _on_InputPixels_text_changed(text):
	pixels = int(text)
	pixels = clamp(pixels, 12, 5000)
	if (int(text) > 5000):
		$HBoxContainer/Settings/VBoxContainer/InputPixels.text = str(pixels)
	
	params.size_px = pixels
	_apply()
	planet_node.position = gen.frame_origin(params)

	await get_tree().process_frame
	viewport.size = gen.frame_size(params)

func _on_ImportExportColors_pressed():
	$ImportExportPopup.set_current_colors(colors)
	$ImportExportPopup.show_popup()
	
func _on_import_colors_set(i_colors):
	_set_colors(PackedColorArray(i_colors))


func _on_planet_holder_gui_input(event):
	if (event is InputEventMouseMotion || event is InputEventScreenTouch) && Input.is_action_pressed("mouse"):
		var normal = event.position / $HBoxContainer/PlanetHolder.size
		params.custom_light = true
		params.light = normal
		_apply()
		
		if $Panel.visible:
			_close_picker()
