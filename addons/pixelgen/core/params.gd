@tool
class_name PixelGenParams
extends Resource
## Everything needed to recreate one generated asset. Save it as a .tres to keep
## a preset; the same params always give the same pixels.

## Which generator these params are for (see PixelGenRegistry).
@export var generator_id: StringName
@export var random_seed: int = 0
## Size of the main body in pixels. Rings, disks and flares may make the frame bigger.
@export_range(12, 5000) var size_px: int = 100

## Palette in the generator's colour order. Empty = the generator's own default colours.
@export var colors: PackedColorArray
@export var dither := true

## Light position in 0..1 frame coordinates. Only used when custom_light is on;
## otherwise every layer keeps its own default.
@export var custom_light := false
@export var light := Vector2(0.39, 0.39)

## Rotation in radians. Only used when custom_rotation is on; otherwise every
## layer keeps its own default.
@export var custom_rotation := false
@export_range(0.0, 6.28) var rotation := 0.0

@export var hidden_layers: PackedStringArray

## Extra values applied last, keyed "Layer/uniform", e.g. {"Land/river_cutoff": 0.41}.
@export var overrides: Dictionary = {}

## How seeds turn into noise. 0 = PixelPlanets seeding (seed % 1000).
## Bump it only when the same inputs are meant to give different output.
@export var format_version: int = 0
