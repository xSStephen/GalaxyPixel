@tool
class_name PixelGenPlanetLayer
extends Resource
## One shader layer of a planet (land, clouds, ring...). Drawn as a ColorRect.

## How the "time" uniform follows real time while the planet animates live.
enum LiveTime {
	NONE, ## Not animated.
	SIZE_OVER_SPEED, ## time = t * round(size) * 2 / time_speed * live_time_scale
	CONSTANT, ## time = t * 314.15 * live_time_scale (rings and disks)
}

## How a loop position t in [0, 1) maps to the shader, so frame 0 and frame N match.
enum LoopTime {
	NONE, ## Not animated.
	SIZE_OVER_SPEED, ## time = t * round(size) * 2 / time_speed * loop_time_scale
	RING, ## time = t * 314.15 * time_speed * 0.5
	TAU_TIMES_SPEED, ## time = t * 2π * time_speed
	ONE_OVER_SPEED, ## time = t / time_speed
	ROTATION, ## rotation = t * 2π (spins instead of scrolling)
}

const RING_PERIOD := 314.15

@export var name: String
## Shader and default values. Nodes get their own copy.
@export var material: ShaderMaterial
## Layer size relative to the planet body (rings and disks are 3, star flares 2).
## Bigger layers are centred on the body.
@export var scale := 1.0
@export var rotation_offset := 0.0
@export var uses_light := true
@export var uses_seed := true
@export var uses_rotation := true
@export var uses_dither := false
@export var live_time := LiveTime.SIZE_OVER_SPEED
@export var live_time_scale := 0.02
@export var loop_time := LoopTime.SIZE_OVER_SPEED
@export var loop_time_scale := 1.0
## Uniforms rolled from the seed: uniform name -> Vector2(min, max).
@export var seeded_ranges: Dictionary = {}


static func _size_over_speed(mat: ShaderMaterial) -> float:
	return (round(mat.get_shader_parameter("size")) * 2.0) / mat.get_shader_parameter("time_speed")


func apply_live_time(mat: ShaderMaterial, t: float) -> void:
	match live_time:
		LiveTime.SIZE_OVER_SPEED:
			mat.set_shader_parameter("time", t * _size_over_speed(mat) * live_time_scale)
		LiveTime.CONSTANT:
			mat.set_shader_parameter("time", t * RING_PERIOD * live_time_scale)


func apply_loop_time(mat: ShaderMaterial, t: float) -> void:
	match loop_time:
		LoopTime.SIZE_OVER_SPEED:
			mat.set_shader_parameter("time", t * _size_over_speed(mat) * loop_time_scale)
		LoopTime.RING:
			mat.set_shader_parameter("time", t * RING_PERIOD * mat.get_shader_parameter("time_speed") * 0.5)
		LoopTime.TAU_TIMES_SPEED:
			mat.set_shader_parameter("time", t * PI * 2 * mat.get_shader_parameter("time_speed"))
		LoopTime.ONE_OVER_SPEED:
			mat.set_shader_parameter("time", t * (1.0 / mat.get_shader_parameter("time_speed")))
		LoopTime.ROTATION:
			mat.set_shader_parameter("rotation", t * PI * 2.0)
