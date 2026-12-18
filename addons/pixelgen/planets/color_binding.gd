@tool
class_name PixelGenColorBinding
extends Resource
## A run of `count` palette colours written to one colour-array uniform on one
## or more layers. A planet's palette is its bindings laid end to end.

@export var layers: PackedStringArray
@export var uniform: StringName = &"colors"
@export var count: int = 0
