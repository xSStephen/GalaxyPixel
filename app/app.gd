extends Control
## PixelPlanets: the standalone generator app.
##
## Left: the live preview (drag on it to move the light). Right: three tabs.
##   PLANET  type, seed, size, rotation, dither, colours, layers
##   TUNE    every shader value of the current generator (from describe_params())
##   EXPORT  Arkerion sheet / sprite sheet / PNG / GIF into any folder, batches, presets
##   GALAXY  a whole galaxy from one seed and a style (planet types + colour theme),
##           shown as a grid on the left; click a planet to open it in PLANET
##   ENEMY   a planet's enemies (5 regulars, 4 elites, mini-boss) recoloured from
##           hand-made designs in a folder you choose (e.g. Arkerion's enemies)
## Everything renders through the pixelgen core (addons/pixelgen), so what you
## export is exactly what a saved preset re-bakes.
##
## Run with  -- --selftest  to check an exported build without the UI.

const THEME := preload("res://GUI/Theme.tres")
const STARS := preload("res://stars.png")
const STAR_PARTICLES := preload("res://GUI/StarParticles.tres")
const SETTINGS_PATH := "user://settings.cfg"
const PANEL_WIDTH := 384
const PRESET_EXT := ".pixelgen.tres"

const BACKGROUND_SHADER := """
shader_type canvas_item;
uniform vec2 offset = vec2(0.0);
float rand(vec2 coord) { return fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) * 43758.5453); }
vec2 rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}
void fragment() {
	vec2 uv = rotate(UV, TIME * 0.2);
	vec4 col = vec4(1.0) + rand(UV + vec2(TIME * 0.0000001, 0.0)) * 0.03;
	col = col * vec4(
		abs(sin(uv.x * cos(offset.x) + TIME * 0.105)),
		abs(sin((cos(uv.x + uv.y) + cos(offset.x + offset.y) + TIME * 0.059))),
		abs(cos(uv.y * sin(offset.y) + TIME * 0.0253)),
		1.0);
	COLOR = col;
}
"""

enum Output { ARKERION_SHEET, GRID_SHEET, PNG, GIF }
const OUTPUT_NAMES := {
	Output.ARKERION_SHEET: "ARKERION SHEET",
	Output.GRID_SHEET: "SPRITE SHEET",
	Output.PNG: "PNG",
	Output.GIF: "GIF",
}

var generators: Array[PixelGenerator] = []
var gen: PixelGenerator
var params: PixelGenParams
var planet_node: Node2D
var baker: PixelGenFrameBaker
var busy := false

## Where exports go. Remembered between runs.
var export_folder := ""
## Open the folder in Finder after an export (tests turn this off).
var reveal_exports := true
## Where settings are remembered. Tests point this elsewhere before adding the app to the tree.
var settings_path := SETTINGS_PATH
## Each seed picks its own palette (off = the planet's normal colours).
var palette_from_seed := false

# Preview
var _viewport: SubViewport
var _preview_area: Control
var _preview: TextureRect
var _particles: GPUParticles2D

# Tabs
var _tab_buttons: Array[Button] = []
var _tabs: Array[Control] = []

# PLANET tab
var _type: OptionButton
var _seed: LineEdit
var _pixels: LineEdit
var _rotation: HSlider
var _dither: Button
var _from_seed: Button
var _color_flow: HFlowContainer
var _layer_flow: HFlowContainer
var _color_popup: PopupPanel
var _color_picker: ColorPicker
var _editing_color := -1
var _colors_dialog: AcceptDialog
var _colors_text: TextEdit

# TUNE tab
var _tune_box: VBoxContainer

# GALAXY tab
var galaxy: PixelGenGalaxyStyle
var _galaxy_styles: Array[PixelGenGalaxyStyle] = []
var _galaxy_baker: PixelGenFrameBaker
var _galaxy_grid: Control
var _galaxy_params: Array[PixelGenParams] = []
var _galaxy_cells: Array[Dictionary] = []
var _galaxy_dirty := false
var _galaxy_running := false
var _galaxy_style_pick: OptionButton
var _galaxy_seed: LineEdit
var _galaxy_count: LineEdit
var _galaxy_color: Button
var _galaxy_color_popup: PopupPanel
var _galaxy_sliders := {}
var _galaxy_from_type: Button
var _galaxy_types: VBoxContainer
var _galaxy_button: Button
var _galaxy_enemies: Button

# ENEMY tab
## Folder with enemy sprites (see PixelGenSpriteLibrary). Remembered between runs.
## Empty = the built-in copy in BUILT_IN_ENEMIES (packed into the app when present).
var enemy_folder := ""
const BUILT_IN_ENEMIES := "res://enemy_library"
var _enemy_empty_note: Label
var library := PixelGenSpriteLibrary.new()
var recolor_gen := PixelGenRecolor.new(library)
var roster: PixelGenEnemyRoster
var _enemy_grid: Control
var _enemy_cells: Array[Dictionary] = []
var _enemy_folder_label: Label
var _enemy_seed: LineEdit
var _enemy_recolor: Button
var _enemy_sliders := {}
var _enemy_swatch: ColorRect
var _enemy_button: Button
var _enemy_timer: Timer

# EXPORT tab
var _output: OptionButton
var _grid_row: HBoxContainer
var _cols: LineEdit
var _rows: LineEdit
var _margin: LineEdit
var _gif_row: HBoxContainer
var _gif_frames: LineEdit
var _gif_seconds: LineEdit
var _folder_label: Label
var _name: LineEdit
var _index: LineEdit
var _count: LineEdit
var _export_button: Button
var _batch_button: Button

# Bottom
var _progress: ProgressBar
var _cancel: Button
var _status: Label


func _ready() -> void:
	theme = THEME
	generators = PixelGenRegistry.all()
	baker = PixelGenFrameBaker.new()
	add_child(baker)
	baker.progress.connect(func(done: int, total: int) -> void:
		_progress.max_value = total
		_progress.value = done)
	_galaxy_baker = PixelGenFrameBaker.new()
	add_child(_galaxy_baker)
	_galaxy_styles = PixelGenRegistry.galaxy_styles()
	galaxy = _galaxy_styles[0].duplicate(true) if not _galaxy_styles.is_empty() else PixelGenGalaxyStyle.new()
	_fit_window_to_screen()
	export_folder = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("PixelPlanets")
	if "--selftest" in OS.get_cmdline_user_args():
		settings_path = "user://selftest_settings.cfg"
	_load_settings()
	_build_background()
	_build_layout()
	randomize()
	_seed.text = str(randi() % 2147483647)
	_select_generator(0)
	resized.connect(_on_resized)
	_on_resized.call_deferred()
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest.call_deferred()


# =============================================================================
# Layout
# =============================================================================

## The app is drawn on a 640x400 canvas. Open the window at the largest
## whole-number multiple of that which fits the screen, so pixels stay crisp
## (4x on a 15" Retina MacBook). Window sizes are in physical pixels, so this
## also accounts for Retina screens. When run inside the editor's game panel,
## the editor decides the size.
func _fit_window_to_screen() -> void:
	# Scale smoothly to whatever size the window has, so it is always filled
	# (whole-number-only scaling left black borders in odd-sized windows).
	get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if OS.has_feature("web") or Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	var base := Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	# Leave room for the title bar and a little margin around the window.
	var room := usable.size - Vector2i(64, 64 + int(48 * DisplayServer.screen_get_scale(screen)))
	var factor: int = max(1, min(room.x / base.x, room.y / base.y))
	var window_size := base * factor
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_position(usable.position + (usable.size - window_size) / 2)


func _build_background() -> void:
	var bg := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BACKGROUND_SHADER
	bg.material = mat
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.83)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_particles = GPUParticles2D.new()
	var pmat := CanvasItemMaterial.new()
	pmat.particles_animation = true
	pmat.particles_anim_h_frames = 11
	pmat.particles_anim_v_frames = 1
	_particles.material = pmat
	_particles.process_material = STAR_PARTICLES.duplicate()
	_particles.texture = STARS
	_particles.amount = 60
	_particles.lifetime = 50.0
	_particles.preprocess = 50.0
	_particles.modulate = Color(1, 1, 1, 0.5)
	add_child(_particles)


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# Preview: a SubViewport shown at a whole-number scale so pixels stay square.
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_preview_area = Control.new()
	_preview_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_area.resized.connect(_layout_preview)
	root.add_child(_preview_area)
	_preview = TextureRect.new()
	_preview.texture = _viewport.get_texture()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview.gui_input.connect(_on_preview_input)
	_preview_area.add_child(_preview)
	_galaxy_grid = Control.new()
	_galaxy_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_galaxy_grid.visible = false
	_preview_area.add_child(_galaxy_grid)
	_preview_area.resized.connect(_layout_galaxy)
	_enemy_grid = Control.new()
	_enemy_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enemy_grid.visible = false
	_preview_area.add_child(_enemy_grid)
	_enemy_empty_note = _label("NO ENEMY DESIGNS YET.\nCHOOSE A FOLDER IN THE ENEMY TAB.")
	_enemy_empty_note.set_anchors_preset(Control.PRESET_CENTER)
	_enemy_empty_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_grid.add_child(_enemy_empty_note)
	_preview_area.resized.connect(_layout_enemies)

	# Right panel: tab buttons, scrolling tab pages, status line.
	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.add_theme_constant_override("separation", 4)
	root.add_child(panel)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	panel.add_child(tab_row)
	var group := ButtonGroup.new()
	var pages := VBoxContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(pages)
	for i in 5:
		var b := Button.new()
		b.text = ["PLANET", "TUNE", "EXPORT", "GALAXY", "ENEMY"][i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(show_tab.bind(i))
		tab_row.add_child(b)
		_tab_buttons.append(b)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.x = PANEL_WIDTH
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 3)
		scroll.add_child(page)
		pages.add_child(scroll)
		_tabs.append(scroll)
	_build_planet_tab(_tabs[0].get_child(0))
	_build_tune_tab(_tabs[1].get_child(0))
	_build_export_tab(_tabs[2].get_child(0))
	_build_galaxy_tab(_tabs[3].get_child(0))
	_build_enemy_tab(_tabs[4].get_child(0))

	var progress_row := HBoxContainer.new()
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 10
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.add_theme_stylebox_override("background", _box(Color(0, 0, 0)))
	_progress.add_theme_stylebox_override("fill", _box(Color(1, 1, 1)))
	_cancel = _button("CANCEL", func() -> void: baker.cancel())
	progress_row.add_child(_progress)
	progress_row.add_child(_cancel)
	progress_row.visible = false
	panel.add_child(progress_row)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 34
	panel.add_child(_status)
	show_tab(0)
	_status.text = "READY."


func show_tab(index: int) -> void:
	for i in _tabs.size():
		_tabs[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)
	# The GALAXY tab shows the whole galaxy on the left instead of one planet.
	_preview.visible = index < 3
	_galaxy_grid.visible = index == 3
	_enemy_grid.visible = index == 4
	if index == 4:
		refresh_enemies()
	if index == 3:
		refresh_galaxy()


func _build_planet_tab(page: VBoxContainer) -> void:
	_type = OptionButton.new()
	_type.fit_to_longest_item = false # 4.7 sizes items at the popup's 2x font
	for g in generators:
		_type.add_item(g.get_display_name())
	_type.item_selected.connect(_select_generator)
	_type.focus_mode = Control.FOCUS_NONE
	_section(page, "TYPE:", _type)

	_seed = LineEdit.new()
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.text_submitted.connect(func(_t: String) -> void: _on_seed_changed())
	_seed.focus_exited.connect(_on_seed_changed)
	_section(page, "SEED:", _hbox([_seed, _button("RAND", func() -> void:
		_seed.text = str(randi() % 2147483647)
		_on_seed_changed())]))

	_pixels = LineEdit.new()
	_pixels.text = "100"
	_pixels.text_submitted.connect(func(_t: String) -> void: _on_pixels_changed())
	_pixels.focus_exited.connect(_on_pixels_changed)
	_section(page, "PIXELS:", _pixels)

	_rotation = HSlider.new()
	_rotation.max_value = 6.28
	_rotation.step = 0.01
	_rotation.focus_mode = Control.FOCUS_NONE
	_rotation.value_changed.connect(func(v: float) -> void:
		params.custom_rotation = true
		params.rotation = v
		_apply())
	_section(page, "ROTATION:", _rotation)

	_dither = _toggle(true, func(on: bool) -> void:
		params.dither = on
		_apply())
	page.add_child(_hbox([_label("DITHER:", true), _dither]))

	page.add_child(_label("COLORS:"))
	_color_flow = HFlowContainer.new()
	_color_flow.add_theme_constant_override("h_separation", 2)
	_color_flow.add_theme_constant_override("v_separation", 2)
	page.add_child(_color_flow)
	_from_seed = _toggle(palette_from_seed, func(on: bool) -> void:
		palette_from_seed = on
		_save_settings()
		if on:
			_set_colors(_seed_palette()))
	page.add_child(_hbox([_label("FROM SEED:", true), _from_seed]))
	page.add_child(_hbox([
		_button("RANDOM", func() -> void:
			_from_seed.button_pressed = false
			_set_colors(gen.random_colors())),
		_button("RESET", func() -> void:
			_from_seed.button_pressed = false
			_set_colors(gen.default_colors())),
	]))
	page.add_child(_button("IMPORT / EXPORT", _open_colors_dialog))

	page.add_child(_label("LAYERS:"))
	_layer_flow = HFlowContainer.new()
	_layer_flow.add_theme_constant_override("h_separation", 10)
	_layer_flow.add_theme_constant_override("v_separation", 2)
	page.add_child(_layer_flow)

	var hint := _label("DRAG ON THE PLANET TO MOVE THE LIGHT.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate.a = 0.6
	page.add_child(hint)

	_color_popup = PopupPanel.new()
	_color_picker = ColorPicker.new()
	_color_picker.color_changed.connect(_on_picker_color_changed)
	_color_popup.add_child(_color_picker)
	add_child(_color_popup)

	_colors_dialog = AcceptDialog.new()
	_colors_dialog.title = "Colours (one hex code per line)"
	_colors_dialog.ok_button_text = "Apply"
	_colors_text = TextEdit.new()
	_colors_text.custom_minimum_size = Vector2(220, 180)
	var box := VBoxContainer.new()
	box.add_child(_colors_text)
	box.add_child(_hbox([
		_button("COPY", func() -> void: DisplayServer.clipboard_set(_colors_text.text)),
		_button("PASTE", func() -> void: _colors_text.text = DisplayServer.clipboard_get()),
	]))
	_colors_dialog.add_child(box)
	_colors_dialog.confirmed.connect(_apply_colors_text)
	add_child(_colors_dialog)


func _build_tune_tab(page: VBoxContainer) -> void:
	var hint := _label("EVERY SHADER VALUE OF THIS PLANET TYPE. SAVED IN PRESETS.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate.a = 0.6
	page.add_child(hint)
	page.add_child(_button("RESET ALL", func() -> void:
		params.overrides.clear()
		_apply()
		_rebuild_tune()))
	_tune_box = VBoxContainer.new()
	_tune_box.add_theme_constant_override("separation", 1)
	page.add_child(_tune_box)


func _build_export_tab(page: VBoxContainer) -> void:
	_output = OptionButton.new()
	_output.fit_to_longest_item = false # 4.7 sizes items at the popup's 2x font
	_output.focus_mode = Control.FOCUS_NONE
	for o in OUTPUT_NAMES:
		_output.add_item(OUTPUT_NAMES[o], o)
	_output.item_selected.connect(func(_i: int) -> void:
		_update_output_rows()
		_save_settings())
	_section(page, "OUTPUT:", _output)

	_cols = _number("10")
	_rows = _number("6")
	_margin = _number("0")
	_grid_row = _hbox([_label("COLS"), _cols, _label("ROWS"), _rows, _label("GAP"), _margin])
	page.add_child(_grid_row)
	_gif_frames = _number("60")
	_gif_seconds = _number("3")
	_gif_row = _hbox([_label("FRAMES"), _gif_frames, _label("SECONDS"), _gif_seconds])
	page.add_child(_gif_row)
	var arkerion_hint := _label("50 X 3 FRAMES, NO GAP: WHAT ARKERION LOADS AS PLANET_<ID>.PNG.")
	arkerion_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	arkerion_hint.modulate.a = 0.6
	arkerion_hint.name = "ArkerionHint"
	page.add_child(arkerion_hint)

	page.add_child(_label("FOLDER:"))
	_folder_label = Label.new()
	_folder_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_folder_label.modulate.a = 0.8
	page.add_child(_folder_label)
	page.add_child(_hbox([
		_button("CHOOSE", _choose_folder),
		_button("OPEN", func() -> void:
			DirAccess.make_dir_recursive_absolute(export_folder)
			OS.shell_open(export_folder)),
	]))

	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.tooltip_text = "{n} = number, {seed}, {type}"
	_name.text_changed.connect(func(_t: String) -> void: _save_settings())
	_index = _number("21")
	_section(page, "NAME:  {N} {SEED} {TYPE}", _hbox([_name, _label("N"), _index]))

	_export_button = _button("EXPORT", export_current)
	page.add_child(_export_button)
	_count = _number("10")
	_batch_button = _button("EXPORT BATCH", export_batch)
	page.add_child(_hbox([_label("BATCH"), _count, _batch_button]))
	var batch_hint := _label("NEXT SEEDS, SAME SETTINGS. BAD SEEDS ARE SKIPPED.")
	batch_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	batch_hint.modulate.a = 0.6
	page.add_child(batch_hint)

	page.add_child(_label("PRESET:"))
	page.add_child(_hbox([_button("SAVE", _choose_save_preset), _button("LOAD", _choose_load_preset)]))

	_name.text = _setting("name", "planet_{n}")
	_output.select(_output.get_item_index(int(_setting("output", Output.ARKERION_SHEET))))
	_update_output_rows()
	_update_folder_label()


func _update_output_rows() -> void:
	var o := _output.get_selected_id()
	_grid_row.visible = o == Output.GRID_SHEET
	_gif_row.visible = o == Output.GIF
	_tabs[2].get_child(0).get_node("ArkerionHint").visible = o == Output.ARKERION_SHEET


func _on_resized() -> void:
	_particles.position = size * 0.5
	(_particles.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(size.x * 0.5, size.y * 0.5, 1)
	_layout_preview()


func _layout_preview() -> void:
	if gen == null or params == null:
		return
	var frame := Vector2(gen.frame_size(params))
	var area := _preview_area.size
	var s: float = max(1.0, floor(min(area.x / frame.x, area.y / frame.y)))
	if area.x < frame.x or area.y < frame.y:
		s = min(area.x / frame.x, area.y / frame.y)
	_preview.size = frame * s
	_preview.position = ((area - _preview.size) * 0.5).floor()


# --- small UI helpers --------------------------------------------------------

func _label(text: String, fixed := false) -> Label:
	var l := Label.new()
	l.text = text
	if fixed:
		l.custom_minimum_size.x = 120
	return l


func _section(page: VBoxContainer, title: String, control: Control) -> void:
	page.add_child(_label(title))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(control)


func _hbox(controls: Array) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	for c in controls:
		if c is Button or c is LineEdit or c is HSlider:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(c)
	return box


func _button(text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_pressed)
	return b


## An ON/OFF button like the original Dither switch.
func _toggle(on: bool, on_toggled: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.button_pressed = on
	b.text = "ON" if on else "OFF"
	b.toggled.connect(func(pressed: bool) -> void:
		b.text = "ON" if pressed else "OFF"
		on_toggled.call(pressed))
	return b


func _number(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size.x = 44
	return e


func _box(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	return s


# =============================================================================
# Generator, seed, preview
# =============================================================================

func _select_generator(index: int) -> void:
	_type.select(index)
	gen = generators[index]
	params = gen.make_params(int(_seed.text))
	params.size_px = clampi(int(_pixels.text), 12, 5000)
	params.dither = _dither.button_pressed
	if palette_from_seed:
		params.colors = _seed_palette()
	# A new type starts with its own rotation; don't show the old one.
	_rotation.set_value_no_signal(0.0)
	_rebuild_planet()


## (Re)creates the preview node and every control that depends on the generator.
func _rebuild_planet() -> void:
	if planet_node:
		planet_node.queue_free()
	planet_node = gen.create_node(params)
	planet_node.position = gen.frame_origin(params)
	_viewport.size = gen.frame_size(params)
	_viewport.add_child(planet_node)
	_rebuild_colors()
	_rebuild_layers()
	_rebuild_tune()
	_layout_preview()


func _apply() -> void:
	gen.apply(planet_node, params)


func _seed_palette() -> PackedColorArray:
	return gen.random_colors(PixelGenSeedStream.new(params.random_seed).derive("palette"))


func _on_seed_changed() -> void:
	var value := int(_seed.text)
	if params == null or value == params.random_seed:
		return
	params.random_seed = value
	if palette_from_seed:
		_set_colors(_seed_palette())
	_apply()


func _on_pixels_changed() -> void:
	var value := clampi(int(_pixels.text), 12, 5000)
	_pixels.text = str(value)
	if value == params.size_px:
		return
	params.size_px = value
	_apply()
	planet_node.position = gen.frame_origin(params)
	_viewport.size = gen.frame_size(params)
	_layout_preview()


func _on_preview_input(event: InputEvent) -> void:
	var dragging: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	if dragging:
		params.custom_light = true
		params.light = (event.position / _preview.size).clamp(Vector2.ZERO, Vector2.ONE)
		_apply()
		_color_popup.hide()


# --- colours ------------------------------------------------------------------

func _current_colors() -> PackedColorArray:
	return params.colors if not params.colors.is_empty() else gen.default_colors()


func _set_colors(colors: PackedColorArray) -> void:
	params.colors = colors
	_apply()
	_rebuild_colors()


func _rebuild_colors() -> void:
	for c in _color_flow.get_children():
		c.queue_free()
	var colors := _current_colors()
	for i in colors.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(22, 16)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "#" + colors[i].to_html(false)
		for state in ["normal", "hover", "pressed"]:
			var box := _box(colors[i])
			box.border_color = Color.WHITE if state == "hover" else Color.BLACK
			box.set_border_width_all(1)
			b.add_theme_stylebox_override(state, box)
		b.pressed.connect(_edit_color.bind(i, b))
		_color_flow.add_child(b)


func _edit_color(index: int, button: Button) -> void:
	_editing_color = index
	_color_picker.color = _current_colors()[index]
	_color_popup.popup(Rect2i(Vector2i(button.get_screen_position()) + Vector2i(0, int(button.size.y)), Vector2i.ZERO))


func _on_picker_color_changed(color: Color) -> void:
	if _editing_color < 0:
		return
	var colors := _current_colors()
	colors[_editing_color] = color
	_from_seed.button_pressed = false
	params.colors = colors
	_apply()
	var b := _color_flow.get_child(_editing_color) as Button
	for state in ["normal", "hover", "pressed"]:
		(b.get_theme_stylebox(state) as StyleBoxFlat).bg_color = color


func _open_colors_dialog() -> void:
	_colors_text.text = "\n".join(Array(_current_colors()).map(func(c: Color) -> String: return "#" + c.to_html(false)))
	_colors_dialog.popup_centered()


func _apply_colors_text() -> void:
	var colors := PackedColorArray()
	for line in _colors_text.text.replace(",", "\n").split("\n", false):
		if Color.html_is_valid(line.strip_edges()):
			colors.append(Color.html(line.strip_edges()))
	var defaults := gen.default_colors()
	while colors.size() < defaults.size():
		colors.append(defaults[colors.size()])
	colors.resize(defaults.size())
	_from_seed.button_pressed = false
	_set_colors(colors)


# --- layers ---------------------------------------------------------------------

func _rebuild_layers() -> void:
	for c in _layer_flow.get_children():
		c.queue_free()
	for layer_name in gen.layer_names():
		var b := Button.new()
		b.text = layer_name.to_upper()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = not params.hidden_layers.has(layer_name)
		b.modulate.a = 1.0 if b.button_pressed else 0.4
		b.toggled.connect(func(on: bool) -> void:
			b.modulate.a = 1.0 if on else 0.4
			if on:
				params.hidden_layers.remove_at(params.hidden_layers.find(layer_name))
			else:
				params.hidden_layers.append(layer_name)
			_apply())
		_layer_flow.add_child(b)


# --- tuning ---------------------------------------------------------------------

func _rebuild_tune() -> void:
	for c in _tune_box.get_children():
		c.queue_free()
	var last_layer := ""
	for d in gen.describe_params():
		var key: String = d.name
		var layer_name := key.get_slice("/", 0)
		if layer_name != last_layer:
			last_layer = layer_name
			var header := _label(layer_name.to_upper())
			header.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
			_tune_box.add_child(header)
		var value = params.overrides.get(key, d["default"])
		var row := _tune_row(key, d, value)
		if row:
			_tune_box.add_child(row)


func _tune_row(key: String, d: Dictionary, value: Variant) -> Control:
	var title := _label(key.get_slice("/", 1).to_lower().replace("_", " "))
	title.custom_minimum_size.x = 130
	title.clip_text = true
	var set_value := func(v: Variant) -> void:
		params.set(PixelGenParams.TUNING_PREFIX + key, v)
		_apply()
	match d.type:
		TYPE_BOOL:
			return _hbox([title, _toggle(bool(value), set_value)])
		TYPE_INT, TYPE_FLOAT:
			if d.hint == PROPERTY_HINT_RANGE:
				var parts: PackedStringArray = d.hint_string.split(",")
				var slider := HSlider.new()
				slider.min_value = float(parts[0])
				slider.max_value = float(parts[1])
				slider.step = 1.0 if d.type == TYPE_INT else (float(parts[2]) if parts.size() > 2 else 0.001)
				slider.focus_mode = Control.FOCUS_NONE
				slider.value = float(value)
				var shown := _label(_fmt(value, d.type))
				shown.custom_minimum_size.x = 64
				shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				slider.value_changed.connect(func(v: float) -> void:
					shown.text = _fmt(v, d.type)
					set_value.call(int(v) if d.type == TYPE_INT else v))
				var row := _hbox([title, slider, shown])
				shown.size_flags_horizontal = Control.SIZE_FILL
				slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				return row
			var edit := _number(_fmt(value, d.type))
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.text_submitted.connect(func(t: String) -> void:
				set_value.call(int(t) if d.type == TYPE_INT else float(t)))
			return _hbox([title, edit])
	return null


func _fmt(v: Variant, type: int) -> String:
	return str(int(v)) if type == TYPE_INT else ("%.3f" % float(v)).rstrip("0").rstrip(".")


# =============================================================================
# Export, batch, presets
# =============================================================================

func _make_asset(file_name: String) -> PixelGenAsset:
	var asset := PixelGenAsset.new()
	asset.params = params.duplicate(true)
	asset.file_name = file_name
	match _output.get_selected_id():
		Output.ARKERION_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.arkerion_planet()
		Output.GRID_SHEET:
			asset.kind = PixelGenAsset.Kind.SHEET
			asset.layout = PixelGenSheetLayout.grid(max(1, int(_cols.text)), max(1, int(_rows.text)), max(0, int(_margin.text)))
		Output.PNG:
			asset.kind = PixelGenAsset.Kind.PNG
		Output.GIF:
			asset.kind = PixelGenAsset.Kind.GIF
			asset.gif_frames = max(2, int(_gif_frames.text))
			asset.gif_frame_delay = max(0.01, float(_gif_seconds.text)) / asset.gif_frames
	return asset


func _file_name(n: int, random_seed: int) -> String:
	return _name.text.format({"n": n, "seed": random_seed, "type": String(gen.get_id()).get_slice(".", 1)})


## Exports the current planet. Returns the files written.
func export_current() -> PackedStringArray:
	if busy:
		return PackedStringArray()
	var asset := _make_asset(_file_name(int(_index.text), params.random_seed))
	_set_busy(true, "EXPORTING %s…" % asset.output_file())
	var result := await PixelGenExporter.render(baker, asset)
	var files := PackedStringArray()
	if result.has("error"):
		_status.text = "NOT EXPORTED: " + result.error
	elif result.is_empty():
		_status.text = "CANCELLED."
	elif OS.has_feature("web"):
		var bytes: PackedByteArray = result.gif if result.has("gif") else result.image.save_png_to_buffer()
		JavaScriptBridge.download_buffer(bytes, asset.output_file(), "image/gif" if result.has("gif") else "image/png")
		_status.text = "DOWNLOADED %s" % asset.output_file()
	else:
		files = PixelGenExporter.save(asset, result, export_folder)
		_status.text = ("SAVED %s + PRESET" % asset.output_file()) if not files.is_empty() else "COULD NOT WRITE TO THE FOLDER."
	_set_busy(false)
	if not files.is_empty() and reveal_exports:
		OS.shell_show_in_file_manager(files[0])
	return files


## Exports Count planets from the next seeds with the current settings.
func export_batch() -> Array[Dictionary]:
	if busy or OS.has_feature("web"):
		return []
	var count: int = clampi(int(_count.text), 1, 500)
	_set_busy(true, "EXPORTING %d…" % count)
	var results := await PixelGenExporter.batch(baker, [gen.get_id()], _make_asset(""), export_folder,
		params.random_seed, count, _name.text, int(_index.text), palette_from_seed)
	var written := results.filter(func(r: Dictionary) -> bool: return not r.files.is_empty()).size()
	var skipped := 0
	for r in results:
		skipped += r.skipped.size()
	_status.text = "SAVED %d OF %d%s." % [written, count, (", SKIPPED %d BAD SEEDS" % skipped) if skipped else ""]
	if not results.is_empty():
		_index.text = str(int(_index.text) + results.size())
	_set_busy(false)
	if written and reveal_exports:
		OS.shell_open(export_folder)
	return results


func _set_busy(on: bool, message := "") -> void:
	busy = on
	_export_button.disabled = on
	_batch_button.disabled = on
	_galaxy_button.disabled = on
	_enemy_button.disabled = on
	_progress.get_parent().visible = on
	_progress.value = 0
	if on:
		_status.text = message


func save_preset(path: String) -> Error:
	if not path.ends_with(PRESET_EXT):
		path = path.get_basename().trim_suffix(".pixelgen") + PRESET_EXT
	var asset := _make_asset(path.get_file().trim_suffix(PRESET_EXT).get_basename())
	var err := ResourceSaver.save(asset, path)
	_status.text = ("SAVED PRESET %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE PRESET."
	return err


func load_preset(path: String) -> bool:
	var asset := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenAsset
	var g := PixelGenRegistry.find(asset.params.generator_id) if asset and asset.params else null
	if g == null:
		_status.text = "NOT A PIXELPLANETS PRESET."
		return false
	_open_params(asset.params.duplicate(true), false)
	match asset.kind:
		PixelGenAsset.Kind.PNG:
			_output.select(_output.get_item_index(Output.PNG))
		PixelGenAsset.Kind.GIF:
			_output.select(_output.get_item_index(Output.GIF))
			_gif_frames.text = str(asset.gif_frames)
			_gif_seconds.text = str(snappedf(asset.gif_frames * asset.gif_frame_delay, 0.01))
		PixelGenAsset.Kind.SHEET:
			if asset.layout.arkerion_compatible:
				_output.select(_output.get_item_index(Output.ARKERION_SHEET))
			else:
				_output.select(_output.get_item_index(Output.GRID_SHEET))
				_cols.text = str(asset.layout.columns)
				_rows.text = str(asset.layout.rows)
				_margin.text = str(asset.layout.margin)
	_update_output_rows()
	if not asset.file_name.is_empty():
		_name.text = asset.file_name
	_status.text = "LOADED %s" % path.get_file()
	return true


## Shows `p` in the PLANET tab (its colours are kept, so FROM SEED goes off).
func _open_params(p: PixelGenParams, rebuild := true) -> void:
	gen = PixelGenRegistry.find(p.generator_id)
	_type.select(generators.find(gen))
	params = p
	_seed.text = str(params.random_seed)
	_pixels.text = str(params.size_px)
	_rotation.set_value_no_signal(params.rotation)
	_dither.set_pressed_no_signal(params.dither)
	_dither.text = "ON" if params.dither else "OFF"
	_from_seed.set_pressed_no_signal(false)
	_from_seed.text = "OFF"
	palette_from_seed = false
	_rebuild_planet()


func _choose_folder() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "Export folder")
	d.current_dir = export_folder
	d.dir_selected.connect(func(dir: String) -> void:
		export_folder = dir
		_update_folder_label()
		_save_settings())
	d.popup_centered_ratio(0.6)


func _choose_save_preset() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save preset")
	d.current_dir = export_folder
	d.current_file = _file_name(int(_index.text), params.random_seed) + PRESET_EXT
	d.file_selected.connect(func(path: String) -> void: save_preset(path))
	d.popup_centered_ratio(0.6)


func _choose_load_preset() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load preset")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_preset(path))
	d.popup_centered_ratio(0.6)


func _file_dialog(mode: FileDialog.FileMode, title: String, filter := "*.pixelgen.tres ; PixelPlanets preset") -> FileDialog:
	var d := FileDialog.new()
	d.file_mode = mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = title
	if mode != FileDialog.FILE_MODE_OPEN_DIR:
		d.filters = PackedStringArray([filter])
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free.call_deferred())
	add_child(d)
	return d


func _update_folder_label() -> void:
	_folder_label.text = export_folder.replace(OS.get_environment("HOME"), "~")


# --- settings ---------------------------------------------------------------------

var _settings := ConfigFile.new()


func _load_settings() -> void:
	if _settings.load(settings_path) == OK:
		export_folder = _settings.get_value("export", "folder", export_folder)
		palette_from_seed = _settings.get_value("planet", "palette_from_seed", palette_from_seed)
		enemy_folder = _settings.get_value("enemies", "library", enemy_folder)


func _setting(key: String, default: Variant) -> Variant:
	return _settings.get_value("export", key, default)


func _save_settings() -> void:
	if _output == null or _name == null:
		return
	_settings.set_value("export", "folder", export_folder)
	_settings.set_value("export", "output", _output.get_selected_id())
	_settings.set_value("export", "name", _name.text)
	_settings.set_value("planet", "palette_from_seed", palette_from_seed)
	_settings.set_value("enemies", "library", enemy_folder)
	_settings.save(settings_path)


# =============================================================================
# GALAXY tab
# =============================================================================

func _build_galaxy_tab(page: VBoxContainer) -> void:
	var hint := _label("A WHOLE GALAXY FROM ONE SEED. CLICK A PLANET ON THE LEFT TO OPEN IT.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate.a = 0.6
	page.add_child(hint)

	_galaxy_style_pick = OptionButton.new()
	_galaxy_style_pick.fit_to_longest_item = false # 4.7 sizes items at the popup's 2x font
	_galaxy_style_pick.focus_mode = Control.FOCUS_NONE
	for st in _galaxy_styles:
		_galaxy_style_pick.add_item(st.display_name.to_upper())
	_galaxy_style_pick.item_selected.connect(func(i: int) -> void:
		set_galaxy_style(_galaxy_styles[i].duplicate(true)))
	_section(page, "STYLE:", _galaxy_style_pick)

	_galaxy_seed = LineEdit.new()
	_galaxy_seed.text_submitted.connect(func(_t: String) -> void: _on_galaxy_seed_changed())
	_galaxy_seed.focus_exited.connect(_on_galaxy_seed_changed)
	_section(page, "GALAXY SEED:", _hbox([_galaxy_seed, _button("RAND", func() -> void:
		_galaxy_seed.text = str(randi() % 2147483647)
		_on_galaxy_seed_changed())]))

	_galaxy_count = _number("10")
	_galaxy_count.text_submitted.connect(func(_t: String) -> void: refresh_galaxy())
	_galaxy_count.focus_exited.connect(refresh_galaxy)
	page.add_child(_hbox([_label("PLANETS", true), _galaxy_count]))

	_galaxy_color = Button.new()
	_galaxy_color.custom_minimum_size = Vector2(0, 16)
	_galaxy_color.focus_mode = Control.FOCUS_NONE
	_galaxy_color.pressed.connect(func() -> void:
		_galaxy_color_popup.popup(Rect2i(Vector2i(_galaxy_color.get_screen_position()) + Vector2i(0, int(_galaxy_color.size.y)), Vector2i.ZERO)))
	page.add_child(_hbox([_label("COLOUR", true), _galaxy_color]))
	_galaxy_color_popup = PopupPanel.new()
	var picker := ColorPicker.new()
	picker.edit_alpha = false
	picker.color_changed.connect(func(c: Color) -> void:
		galaxy.color = c
		_style_color_button()
		refresh_galaxy())
	_galaxy_color_popup.add_child(picker)
	_galaxy_color_popup.about_to_popup.connect(func() -> void: picker.color = galaxy.color)
	add_child(_galaxy_color_popup)

	for spec in [["tint", "TINT", 1.0], ["hue_spread", "HUE SPREAD", 0.5], ["saturation", "SATURATION", 2.0], ["brightness", "BRIGHTNESS", 2.0]]:
		var prop: String = spec[0]
		var row := _slider_row(spec[1], 0.0, spec[2], 0.01, galaxy.get(prop), func(v: float) -> void:
			galaxy.set(prop, v)
			refresh_galaxy())
		_galaxy_sliders[prop] = row.get_child(1)
		page.add_child(row)

	_galaxy_from_type = Button.new()
	_galaxy_from_type.toggle_mode = true
	_galaxy_from_type.focus_mode = Control.FOCUS_NONE
	_galaxy_from_type.toggled.connect(func(on: bool) -> void:
		_galaxy_from_type.text = "TYPE COLOURS" if on else "SEED COLOURS"
		galaxy.start_from_type_colors = on
		refresh_galaxy())
	page.add_child(_hbox([_label("START FROM", true), _galaxy_from_type]))

	page.add_child(_label("PLANET TYPES (HOW OFTEN):"))
	_galaxy_types = VBoxContainer.new()
	_galaxy_types.add_theme_constant_override("separation", 1)
	page.add_child(_galaxy_types)

	_galaxy_enemies = _toggle(true, func(_on: bool) -> void: pass)
	_galaxy_enemies.tooltip_text = "Also export each planet's enemies (needs an enemy folder in the ENEMY tab)"
	page.add_child(_hbox([_label("ENEMIES TOO", true), _galaxy_enemies]))
	_galaxy_button = _button("EXPORT GALAXY", export_galaxy)
	page.add_child(_galaxy_button)
	var export_hint := _label("USES THE EXPORT TAB: OUTPUT, FOLDER, NAME, AND N FOR THE FIRST PLANET.")
	export_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	export_hint.modulate.a = 0.6
	page.add_child(export_hint)
	page.add_child(_label("STYLE FILE:"))
	page.add_child(_hbox([_button("SAVE", _choose_save_style), _button("LOAD", _choose_load_style)]))
	_sync_galaxy_controls()


func _slider_row(title_text: String, min_value: float, max_value: float, step: float, value: float, on_change: Callable) -> HBoxContainer:
	var title := _label(title_text)
	title.custom_minimum_size.x = 130
	title.clip_text = true
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.value = value
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shown := _label(_fmt(value, TYPE_INT if step >= 1.0 else TYPE_FLOAT))
	shown.custom_minimum_size.x = 64
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void:
		shown.text = _fmt(v, TYPE_INT if step >= 1.0 else TYPE_FLOAT)
		on_change.call(v))
	var row := _hbox([title, slider, shown])
	shown.size_flags_horizontal = Control.SIZE_FILL
	return row


func set_galaxy_style(style: PixelGenGalaxyStyle) -> void:
	galaxy = style
	_sync_galaxy_controls()
	refresh_galaxy()


## Puts the style's values into the GALAXY controls (without triggering them).
func _sync_galaxy_controls() -> void:
	_galaxy_seed.text = str(galaxy.galaxy_seed)
	_style_color_button()
	for prop in _galaxy_sliders:
		var slider: HSlider = _galaxy_sliders[prop]
		slider.set_value_no_signal(galaxy.get(prop))
		(slider.get_parent().get_child(2) as Label).text = _fmt(galaxy.get(prop), TYPE_FLOAT)
	_galaxy_from_type.set_pressed_no_signal(galaxy.start_from_type_colors)
	_galaxy_from_type.text = "TYPE COLOURS" if galaxy.start_from_type_colors else "SEED COLOURS"
	for c in _galaxy_types.get_children():
		c.queue_free()
	for g in generators:
		var id := g.get_id()
		var weight := 0.0
		for key in galaxy.planet_types:
			if StringName(key) == id:
				weight = float(galaxy.planet_types[key])
		_galaxy_types.add_child(_slider_row(g.get_display_name().to_upper(), 0, 5, 1, weight, func(v: float) -> void:
			for key in galaxy.planet_types.keys():
				if StringName(key) == id:
					galaxy.planet_types.erase(key)
			if v > 0:
				galaxy.planet_types[String(id)] = v
			refresh_galaxy()))


func _style_color_button() -> void:
	for state in ["normal", "hover", "pressed"]:
		var box := _box(galaxy.color)
		box.border_color = Color.WHITE if state == "hover" else Color.BLACK
		box.set_border_width_all(1)
		_galaxy_color.add_theme_stylebox_override(state, box)


func _on_galaxy_seed_changed() -> void:
	if int(_galaxy_seed.text) != galaxy.galaxy_seed:
		galaxy.galaxy_seed = int(_galaxy_seed.text)
		refresh_galaxy()


## Works out the galaxy's planets again and updates the grid. Calls made while
## it is busy are merged into one more pass, so dragging a slider stays smooth.
func refresh_galaxy() -> void:
	_galaxy_dirty = true
	if _galaxy_running or galaxy == null:
		return
	_galaxy_running = true
	while _galaxy_dirty:
		_galaxy_dirty = false
		var count: int = clampi(int(_galaxy_count.text), 1, 60)
		var size_px: int = params.size_px if params else 100
		var result := await PixelGenExporter.galaxy_planets(_galaxy_baker, galaxy, count, size_px)
		if _galaxy_dirty or result.is_empty():
			continue
		_show_galaxy(result.params)
	_galaxy_running = false
	_status.text = "%d PLANETS. CLICK ONE TO OPEN IT." % _galaxy_params.size() if not _galaxy_params.is_empty() \
		else "THIS STYLE HAS NO PLANET TYPES."


func _show_galaxy(list: Array[PixelGenParams]) -> void:
	_galaxy_params = list
	while _galaxy_cells.size() > list.size():
		var cell: Dictionary = _galaxy_cells.pop_back()
		cell.rect.queue_free()
		cell.viewport.queue_free()
	while _galaxy_cells.size() < list.size():
		var index := _galaxy_cells.size()
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var rect := TextureRect.new()
		rect.texture = vp.get_texture()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_STOP
		rect.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				open_galaxy_planet(index))
		var number := _label("")
		number.modulate.a = 0.7
		rect.add_child(number)
		_galaxy_grid.add_child(rect)
		_galaxy_cells.append({"viewport": vp, "rect": rect, "label": number, "node": null, "gen": null})
	for i in list.size():
		var p := list[i]
		var g := PixelGenRegistry.find(p.generator_id)
		var cell := _galaxy_cells[i]
		if cell.gen != g:
			if cell.node:
				cell.node.queue_free()
			cell.node = g.create_node(p)
			cell.gen = g
			cell.viewport.add_child(cell.node)
		else:
			g.apply(cell.node, p)
		cell.viewport.size = g.frame_size(p)
		cell.node.position = g.frame_origin(p)
		cell.label.text = str(int(_index.text) + i)
		cell.rect.tooltip_text = "%s  SEED %d" % [g.get_display_name().to_upper(), p.random_seed]
	_layout_galaxy()


func _layout_galaxy() -> void:
	var n := _galaxy_cells.size()
	if n == 0:
		return
	var area := _preview_area.size
	var cols: int = clampi(ceili(sqrt(n * area.x / max(area.y, 1.0))), 1, n)
	var rows := ceili(float(n) / cols)
	var cell: float = floor(min(area.x / cols, area.y / rows))
	var offset := ((area - Vector2(cols, rows) * cell) * 0.5).floor()
	for i in n:
		var rect: TextureRect = _galaxy_cells[i].rect
		rect.position = offset + Vector2(i % cols, i / cols) * cell + Vector2(2, 2)
		rect.size = Vector2(cell - 4, cell - 4)


## Opens planet `index` of the galaxy in the PLANET tab, numbered so that EXPORT
## writes it under the same name the galaxy export would use.
func open_galaxy_planet(index: int) -> void:
	if index >= _galaxy_params.size():
		return
	_index.text = str(int(_index.text) + index)
	_open_params(_galaxy_params[index].duplicate(true))
	if not library.ids.is_empty():
		set_roster(galaxy.enemy_rosters(library, index + 1)[index])
	show_tab(0)
	_status.text = "PLANET %s OF THE GALAXY. EXPORT IT FROM THE EXPORT TAB." % _index.text


## Exports every planet of the galaxy plus its style file. Returns one entry per planet.
func export_galaxy() -> Array[Dictionary]:
	if busy or OS.has_feature("web"):
		return []
	var count: int = clampi(int(_galaxy_count.text), 1, 60)
	_set_busy(true, "EXPORTING %d PLANETS…" % count)
	var with_enemies := _galaxy_enemies.button_pressed and not library.ids.is_empty()
	var results := await PixelGenExporter.batch_galaxy(baker, galaxy, _make_asset(""), export_folder,
		count, _name.text, int(_index.text), library if with_enemies else null)
	var written := results.filter(func(r: Dictionary) -> bool: return not r.files.is_empty()).size()
	_status.text = "SAVED %d PLANETS%s + STYLE FILE." % [written, " WITH ENEMIES" if with_enemies else ""]
	_set_busy(false)
	if written and reveal_exports:
		OS.shell_open(export_folder)
	return results


func _choose_save_style() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save galaxy style", "*.galaxy.tres ; Galaxy style")
	d.current_dir = export_folder
	d.current_file = galaxy.file_name()
	d.file_selected.connect(func(path: String) -> void: save_galaxy_style(path))
	d.popup_centered_ratio(0.6)


func _choose_load_style() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load galaxy style", "*.galaxy.tres ; Galaxy style")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_galaxy_style(path))
	d.popup_centered_ratio(0.6)


func save_galaxy_style(path: String) -> Error:
	if not path.ends_with(".galaxy.tres"):
		path = path.get_basename().trim_suffix(".galaxy") + ".galaxy.tres"
	var err := ResourceSaver.save(galaxy, path)
	_status.text = ("SAVED STYLE %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE STYLE."
	return err


func load_galaxy_style(path: String) -> bool:
	var style := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenGalaxyStyle
	if style == null:
		_status.text = "NOT A GALAXY STYLE."
		return false
	set_galaxy_style(style)
	_status.text = "LOADED STYLE %s" % path.get_file()
	return true


# =============================================================================
# ENEMY tab
# =============================================================================

## Short enough to fit a grid cell; the full slot name is in the tooltip.
const ENEMY_SLOT_NAMES := ["GRUNT", "SPREAD", "TANK", "THREAT", "SPICE", "ELITE1", "ELITE2", "ELITE3", "ELITE4", "MINI"]
const ENEMY_SLOT_TITLES := ["Grunt", "Spreader", "Tank", "Threat", "Spice", "Elite 1", "Elite 2", "Elite 3", "Elite 4", "Mini-boss"]


func _build_enemy_tab(page: VBoxContainer) -> void:
	var hint := _label("A PLANET'S ENEMIES, RECOLOURED FROM HAND-MADE DESIGNS. CLICK ONE ON THE LEFT TO SWAP IT (RIGHT-CLICK: BACK).")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate.a = 0.6
	page.add_child(hint)

	page.add_child(_label("ENEMY FOLDER:"))
	_enemy_folder_label = Label.new()
	_enemy_folder_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_enemy_folder_label.modulate.a = 0.8
	page.add_child(_enemy_folder_label)
	page.add_child(_hbox([_button("CHOOSE", _choose_enemy_folder), _button("BUILT-IN", func() -> void:
		set_enemy_folder("")
		_save_settings())]))

	_enemy_seed = LineEdit.new()
	_enemy_seed.text = "1"
	_enemy_seed.text_submitted.connect(func(_t: String) -> void: _new_roster())
	_section(page, "ROSTER SEED:", _hbox([_enemy_seed, _button("RAND", func() -> void:
		_enemy_seed.text = str(randi() % 2147483647)
		_new_roster())]))

	_enemy_recolor = _toggle(true, func(on: bool) -> void:
		roster.recolor = on
		_queue_enemy_refresh())
	page.add_child(_hbox([_label("RECOLOUR", true), _enemy_recolor]))
	_enemy_swatch = ColorRect.new()
	_enemy_swatch.custom_minimum_size = Vector2(0, 10)
	page.add_child(_enemy_swatch)
	for spec in [["hue", "HUE", 1.0], ["body_tint", "METAL TINT", 1.0], ["unify", "UNIFY", 1.0], ["saturation", "SATURATION", 2.0], ["brightness", "BRIGHTNESS", 2.0]]:
		var prop: String = spec[0]
		var row := _slider_row(spec[1], 0.0, spec[2], 0.01, 0.0, func(v: float) -> void:
			roster.set(prop, v)
			_queue_enemy_refresh())
		_enemy_sliders[prop] = row.get_child(1)
		page.add_child(row)
	page.add_child(_button("MATCH PLANET COLOUR", match_planet_colour))

	_enemy_button = _button("EXPORT ENEMIES", export_enemies)
	page.add_child(_enemy_button)
	var export_hint := _label("WRITES <NAME>_REGULAR_ENEMY.PNG, _ELITE_ENEMY.PNG AND _MINI_BOSS.PNG WITH THE EXPORT TAB'S FOLDER AND NAME.")
	export_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	export_hint.modulate.a = 0.6
	page.add_child(export_hint)
	page.add_child(_label("ROSTER FILE:"))
	page.add_child(_hbox([_button("SAVE", _choose_save_roster), _button("LOAD", _choose_load_roster)]))

	_enemy_timer = Timer.new()
	_enemy_timer.one_shot = true
	_enemy_timer.wait_time = 0.12
	_enemy_timer.timeout.connect(refresh_enemies)
	add_child(_enemy_timer)

	set_enemy_folder(enemy_folder)


## Points the tab at a folder of enemy sprites; "" = the built-in library.
## Returns the number of designs found.
func set_enemy_folder(folder: String) -> int:
	enemy_folder = folder
	var path := folder if not folder.is_empty() else BUILT_IN_ENEMIES
	var found := library.scan(path)
	if found == 0:
		library.ids = PackedStringArray()
	if found == 0:
		_enemy_folder_label.text = "NO DESIGNS FOUND. CHOOSE A FOLDER LIKE FINAL-SPACE/ASSETS/SPRITES/ENEMIES."
	elif folder.is_empty():
		_enemy_folder_label.text = "BUILT-IN (%d DESIGNS)" % found
	else:
		_enemy_folder_label.text = "%s (%d DESIGNS)" % [folder.replace(OS.get_environment("HOME"), "~"), found]
	_new_roster()
	return found


func _new_roster() -> void:
	var r := PixelGenEnemyRoster.pick(library, int(_enemy_seed.text)) if not library.ids.is_empty() else PixelGenEnemyRoster.new()
	if roster:
		for prop in ["recolor", "hue", "body_tint", "unify", "saturation", "brightness"]:
			r.set(prop, roster.get(prop))
	else:
		r.unify = 0.7
	set_roster(r)


## Shows `r` in the ENEMY tab.
func set_roster(r: PixelGenEnemyRoster) -> void:
	roster = r
	for prop in _enemy_sliders:
		var slider: HSlider = _enemy_sliders[prop]
		slider.set_value_no_signal(roster.get(prop))
		(slider.get_parent().get_child(2) as Label).text = _fmt(roster.get(prop), TYPE_FLOAT)
	_enemy_recolor.set_pressed_no_signal(roster.recolor)
	_enemy_recolor.text = "ON" if roster.recolor else "OFF"
	refresh_enemies()


func _queue_enemy_refresh() -> void:
	_enemy_swatch.color = Color.from_hsv(roster.hue, 0.8, 0.9)
	_enemy_timer.start()


## Renders the roster into the cells on the left.
func refresh_enemies() -> void:
	if _enemy_grid == null or roster == null:
		return
	_enemy_swatch.color = Color.from_hsv(roster.hue, 0.8, 0.9)
	_enemy_empty_note.visible = library.ids.is_empty()
	var slots := roster.slots()
	while _enemy_cells.size() < ENEMY_SLOT_NAMES.size():
		var index := _enemy_cells.size()
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_STOP
		rect.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				swap_enemy(index, 1 if e.button_index == MOUSE_BUTTON_LEFT else -1))
		var label := _label(ENEMY_SLOT_NAMES[index])
		label.modulate.a = 0.7
		rect.add_child(label)
		_enemy_grid.add_child(rect)
		_enemy_cells.append({"rect": rect, "label": label})
	for i in _enemy_cells.size():
		var rect: TextureRect = _enemy_cells[i].rect
		if i < slots.size() and library.has(slots[i][2]):
			rect.texture = ImageTexture.create_from_image(roster.render(recolor_gen, slots[i][2]))
			rect.tooltip_text = "%s: %s" % [ENEMY_SLOT_TITLES[i], slots[i][2]]
		else:
			rect.texture = null
			rect.tooltip_text = ""
	_layout_enemies()
	if _status and not library.ids.is_empty(): # _status doesn't exist yet while the tabs are being built
		_status.text = "ROSTER: %d DESIGNS FROM %d. CLICK ONE TO SWAP IT." % [slots.size(), library.ids.size()]


func _layout_enemies() -> void:
	var n := _enemy_cells.size()
	if n == 0:
		return
	# An even grid like the galaxy view: regulars first, then elites and the mini-boss.
	var area := _preview_area.size
	var cols: int = clampi(ceili(sqrt(n * area.x / max(area.y, 1.0))), 1, n)
	var rows := ceili(float(n) / cols)
	var cell: float = floor(min(area.x / cols, area.y / rows))
	var offset := ((area - Vector2(cols, rows) * cell) * 0.5).floor()
	for i in n:
		var rect: TextureRect = _enemy_cells[i].rect
		rect.position = offset + Vector2(i % cols, i / cols) * cell + Vector2(2, 2)
		rect.size = Vector2(cell - 4, cell - 4)
		var label: Label = _enemy_cells[i].label
		label.clip_text = true
		label.size = Vector2(cell - 4, label.size.y)


## Swaps the design in slot `index` (0-4 regulars, 5-8 elites, 9 mini-boss).
func swap_enemy(index: int, step := 1) -> void:
	if library.ids.is_empty():
		return
	var kind := &"regular" if index < 5 else (&"elite" if index < 9 else &"mini_boss")
	roster.swap(library, kind, index if index < 5 else (index - 5 if index < 9 else 0), step)
	refresh_enemies()


## Sets the enemy hue to the current planet's main colour.
func match_planet_colour() -> void:
	var colors := _current_colors()
	var sum := Vector2.ZERO
	for c in colors:
		sum += Vector2(cos(TAU * c.h), sin(TAU * c.h)) * c.s * c.v
	if sum.length() > 0.0001:
		roster.hue = fposmod(sum.angle() / TAU, 1.0)
		roster.recolor = true
		set_roster(roster)


## Writes the roster's sheets and its .roster.tres. Returns the paths written.
func export_enemies() -> PackedStringArray:
	if busy or library.ids.is_empty() or OS.has_feature("web"):
		if library.ids.is_empty():
			_status.text = "CHOOSE AN ENEMY FOLDER FIRST."
		return PackedStringArray()
	var name := _file_name(int(_index.text), params.random_seed)
	var files := roster.export(recolor_gen, export_folder, name)
	_status.text = ("SAVED %s ENEMIES (%d FILES)" % [name.to_upper(), files.size()]) if files.size() == 4 else "COULD NOT WRITE TO THE FOLDER."
	if files.size() == 4 and reveal_exports:
		OS.shell_show_in_file_manager(files[0])
	return files


func _choose_enemy_folder() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "Enemy sprite folder")
	if not enemy_folder.is_empty():
		d.current_dir = enemy_folder
	d.dir_selected.connect(func(dir: String) -> void:
		set_enemy_folder(dir)
		_save_settings())
	d.popup_centered_ratio(0.6)


func _choose_save_roster() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save roster", "*.roster.tres ; Enemy roster")
	d.current_dir = export_folder
	d.current_file = _file_name(int(_index.text), params.random_seed) + ".roster.tres"
	d.file_selected.connect(func(path: String) -> void: save_roster(path))
	d.popup_centered_ratio(0.6)


func _choose_load_roster() -> void:
	var d := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Load roster", "*.roster.tres ; Enemy roster")
	d.current_dir = export_folder
	d.file_selected.connect(func(path: String) -> void: load_roster(path))
	d.popup_centered_ratio(0.6)


func save_roster(path: String) -> Error:
	if not path.ends_with(".roster.tres"):
		path = path.get_basename().trim_suffix(".roster") + ".roster.tres"
	var err := ResourceSaver.save(roster, path)
	_status.text = ("SAVED ROSTER %s" % path.get_file()) if err == OK else "COULD NOT SAVE THE ROSTER."
	return err


func load_roster(path: String) -> bool:
	var r := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PixelGenEnemyRoster
	if r == null:
		_status.text = "NOT AN ENEMY ROSTER."
		return false
	set_roster(r)
	_status.text = "LOADED ROSTER %s" % path.get_file()
	return true


# =============================================================================
# Self-test for exported builds:  PixelPlanets -- --selftest
# =============================================================================

func _selftest() -> void:
	var lines := [] # an Array, so the lambda below appends to this same list
	var fails := 0
	var check := func(ok: bool, what: String) -> void:
		lines.append(("ok    " if ok else "FAIL  ") + what)
	var dir := OS.get_user_data_dir().path_join("selftest")
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	reveal_exports = false
	var saved_folder := export_folder
	export_folder = dir

	check.call(generators.size() >= 12, "found %d generators in the build" % generators.size())
	var win := DisplayServer.window_get_size()
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	check.call(win.x % 640 == 0 and win.y % 400 == 0 and win.x <= screen.x and win.y <= screen.y and win.x * 2 > screen.x,
		"window %s is a whole multiple of 640x400 and fits the screen %s" % [win, screen])
	_seed.text = "1234567"
	_select_generator(0)
	_output.select(_output.get_item_index(Output.ARKERION_SHEET))
	_name.text = "planet_{n}"
	_index.text = "21"
	var files := await export_current()
	var sheet := Image.load_from_file(dir.path_join("planet_21.png"))
	check.call(files.size() == 2 and sheet != null and sheet.get_size() == Vector2i(5000, 300), "Arkerion sheet + preset written: %s" % [Array(files).map(func(f): return f.get_file())])
	_output.select(_output.get_item_index(Output.GIF))
	_gif_frames.text = "6"
	files = await export_current()
	check.call(files.size() == 2 and FileAccess.get_file_as_bytes(files[0]).slice(0, 6).get_string_from_ascii() == "GIF89a", "GIF written")
	check.call(save_preset(dir.path_join("saved" + PRESET_EXT)) == OK and load_preset(dir.path_join("saved" + PRESET_EXT)), "preset saves and loads")
	_select_generator(generators.find(PixelGenRegistry.find(&"planet.asteroid")))
	_output.select(_output.get_item_index(Output.PNG))
	_seed.text = "5003"
	_on_seed_changed()
	_name.text = "asteroid_{seed}"
	_count.text = "2"
	var results := await export_batch()
	check.call(results.size() == 2 and Array(results[0].skipped) == [5003], "batch skips the tiny asteroid: %s" % [results.map(func(r): return r.seed)])

	check.call(_tab_buttons.size() == 5 and _tab_buttons[4].text == "ENEMY" and roster != null, "ENEMY tab is there")
	if not ResourceLoader.list_directory(BUILT_IN_ENEMIES).is_empty():
		var designs := set_enemy_folder("")
		var efiles := roster.export(recolor_gen, dir, "enemies_test")
		check.call(designs > 0 and efiles.size() == 4, "built-in enemies in the build: %d designs, roster exported" % designs)
	check.call(_galaxy_styles.size() >= 4, "found %d galaxy styles in the build" % _galaxy_styles.size())
	set_galaxy_style(_galaxy_styles[0].duplicate(true))
	_galaxy_count.text = "3"
	_name.text = "galaxy_{n}"
	var planets := await export_galaxy()
	check.call(planets.size() == 3 and FileAccess.file_exists(dir.path_join(galaxy.file_name())), "galaxy export: %s" % [planets.map(func(r): return r.type)])

	export_folder = saved_folder
	for line in lines:
		if line.begins_with("FAIL"):
			fails += 1
	lines.append("app_selftest: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	print("\n".join(PackedStringArray(lines)))
	get_tree().quit(1 if fails else 0)
