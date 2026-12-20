@tool
class_name PixelGenPlanetNode
extends Node2D
## A live, animated planet built from a PixelGenPlanetDef: one ColorRect per
## layer, each with its own copy of the layer's material. Works in the
## generator app, in the editor, or directly in a game.
## Create it with PixelGenShaderPlanet.create_node().

var def: PixelGenPlanetDef
## Animate in real time. set_loop_time() turns this off.
var live_animation := true
var time := 1000.0

var _rects := {}


func setup(planet_def: PixelGenPlanetDef) -> void:
	for rect in _rects.values():
		remove_child(rect)
		rect.queue_free()
	_rects.clear()
	def = planet_def
	for layer in def.layers:
		var rect := ColorRect.new()
		rect.name = layer.name
		rect.material = layer.material.duplicate()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
		_rects[layer.name] = rect


func get_layer_rect(layer_name: String) -> ColorRect:
	return _rects.get(layer_name)


func get_layer_material(layer_name: String) -> ShaderMaterial:
	return _rects[layer_name].material


func set_loop_time(t: float) -> void:
	live_animation = false
	for layer in def.layers:
		layer.apply_loop_time(get_layer_material(layer.name), t)


func _process(delta: float) -> void:
	time += delta
	if live_animation:
		for layer in def.layers:
			layer.apply_live_time(get_layer_material(layer.name), time)
