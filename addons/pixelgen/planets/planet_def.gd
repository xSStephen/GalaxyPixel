@tool
class_name PixelGenPlanetDef
extends Resource
## A planet type as data: its shader layers, how they animate, and how its
## palette maps onto them. Read by PixelGenShaderPlanet.

@export var id: StringName
@export var display_name: String
## Position in generator pickers.
@export var sort_order := 0
## Bottom layer first.
@export var layers: Array[PixelGenPlanetLayer]
## Frame size relative to the body (rings and flares need room).
@export var canvas_scale := 1.0
## Preview zoom used by the standalone app (1, 2 or 2.5).
@export var gui_zoom := 1.0
@export var color_bindings: Array[PixelGenColorBinding]
## A PixelGenPaletteRecipe script.
@export var palette_recipe: Script
## Batch generation skips seeds whose first frame covers less than this
## fraction of the body's size_px x size_px square (0 = keep every seed).
@export_range(0.0, 1.0) var min_coverage := 0.0


func get_layer(layer_name: String) -> PixelGenPlanetLayer:
	for layer in layers:
		if layer.name == layer_name:
			return layer
	return null


func palette_size() -> int:
	var n := 0
	for b in color_bindings:
		n += b.count
	return n
