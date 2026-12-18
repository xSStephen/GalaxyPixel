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
const GIFExporter = preload("res://addons/gdgifexporter/exporter.gd")
const MedianCutQuantization = preload("res://addons/gdgifexporter/quantization/median_cut.gd")

## Every generator the app can show (see PixelGenRegistry).
var generators: Array[PixelGenerator] = []
## The generator and params currently shown; the preview node lives in viewport_planet.
var gen: PixelGenerator
var params: PixelGenParams
var planet_node: Node2D

var pixels = 100.0
var sd = 0
var colors = PackedColorArray()
var should_dither = true
var chosen_type = "Terran Wet"

func _ready():
	generators = PixelGenRegistry.all()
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

func _on_ExportPNG_pressed():
	var frame = gen.frame_size(params)
	var tex = viewport.get_texture().get_image()
	var image = Image.create_empty(frame.x, frame.y, false, Image.FORMAT_RGBA8)
	var source_rect = Rect2(Vector2.ZERO, frame)
	image.blit_rect(tex, source_rect, Vector2(0,0))
	
	save_image(image, chosen_type + " - " + str(sd))

func export_spritesheet(sheet_size, progressbar, pixel_margin = 0.0):
	var frame = gen.frame_size(params)
	progressbar.max_value = sheet_size.x * sheet_size.y
	var sheet = Image.create_empty(frame.x * sheet_size.x + sheet_size.x*pixel_margin + pixel_margin,
				frame.y * sheet_size.y + sheet_size.y*pixel_margin + pixel_margin,
				false, Image.FORMAT_RGBA8)
	
	var index = 0
	for y in range(sheet_size.y):
		for x in range(sheet_size.x + 1):
			gen.set_loop_time(planet_node, lerp(0.0, 1.0, (index)/float((sheet_size.x+1) * sheet_size.y)))
			await get_tree().process_frame
			
			if index != 0:
				var image = viewport.get_texture().get_image()
				var source_rect = Rect2(Vector2.ZERO, frame)
				var destination = Vector2(x - 1,y) * Vector2(frame) + Vector2(x * pixel_margin, (y+1) * pixel_margin)
				sheet.blit_rect(image, source_rect, destination)

			index +=1
			progressbar.value = index
	
	
	gen.set_live(planet_node, true)
	save_image(sheet, chosen_type + " - " + str(sd) + " - spritesheet")
	$Popup.visible = false

func save_image(img, file_name):
	_write_export(img.save_png_to_buffer(), file_name + ".png", "image/png")

# Exports go to user://exports on every desktop platform (res:// is read-only
# in exported builds), and are downloaded by the browser on web.
var export_dir = "user://exports"
## Open the export folder after each export (tests turn this off and use their own folder).
var reveal_exports = true

func _write_export(bytes: PackedByteArray, file_name: String, mime: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(bytes, file_name, mime)
		return
	DirAccess.make_dir_recursive_absolute(export_dir)
	var path = export_dir.path_join(file_name)
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return
	file.store_buffer(bytes)
	file.close()
	var full_path = ProjectSettings.globalize_path(path)
	print("Exported ", full_path)
	if reveal_exports:
		OS.shell_show_in_file_manager(full_path)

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
	cancel_gif = false

var cancel_gif = false
func export_gif(frames, frame_delay, progressbar):
	var frame = gen.frame_size(params)
	var exporter = GIFExporter.new(frame.x, frame.y)
	progressbar.max_value = frames
	
	gen.set_loop_time(planet_node, 0.0)
	await get_tree().process_frame
	
	for i in range(frames):
		if cancel_gif:
			progressbar.value = 0
			gen.set_live(planet_node, true)
			break;
			return;
		
		gen.set_loop_time(planet_node, lerp(0.0, 1.0, float(i)/float(frames)))

		await get_tree().process_frame
		
		var tex = viewport.get_texture().get_image()
		var image = Image.create_empty(frame.x, frame.y, false, Image.FORMAT_RGBA8)
		
		var source_rect = Rect2(Vector2.ZERO, frame)
		image.blit_rect(tex, source_rect, Vector2(0,0))
		exporter.add_frame(image, frame_delay, MedianCutQuantization)
		
		progressbar.value = i
	
	if cancel_gif:
		return
	_write_export(exporter.export_file_data(), chosen_type + " - " + str(sd) + ".gif", "image/gif")

	gen.set_live(planet_node, true)
	$GifPopup.visible = false
	progressbar.visible = false


func _on_GifPopup_cancel_gif():
	cancel_gif = true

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
