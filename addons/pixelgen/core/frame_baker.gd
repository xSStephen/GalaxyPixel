@tool
class_name PixelGenFrameBaker
extends Node
## Renders a generator off-screen into Images. Every export (PNG, sheet, GIF) and
## the regression test go through here, so they all see the same pixels.
## Add it to the scene tree before calling bake().

signal progress(done: int, total: int)

var _cancelled := false


func cancel() -> void:
	_cancelled = true


## Renders `p` once per loop time in `times` (each in [0, 1)).
## Returns one Image per time, or an empty array if cancel() was called.
func bake(gen: PixelGenerator, p: PixelGenParams, times: PackedFloat64Array) -> Array[Image]:
	_cancelled = false
	# CPU generators draw their frames directly: exact, and no viewport needed.
	if not times.is_empty():
		var direct := gen.render_image(p, times[0])
		if direct != null:
			var frames: Array[Image] = [direct]
			for i in range(1, times.size()):
				frames.append(gen.render_image(p, times[i]))
			for i in times.size():
				progress.emit(i + 1, times.size())
			return frames
	# The editor normally redraws only when something changes and sleeps between
	# frames when its window is in the background; render every frame while baking.
	var was_low_processor := OS.low_processor_usage_mode
	OS.low_processor_usage_mode = false
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = gen.frame_size(p)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var node := gen.create_node(p)
	node.position = gen.frame_origin(p)
	vp.add_child(node)

	var images: Array[Image] = []
	for i in times.size():
		if _cancelled:
			images.clear()
			break
		gen.set_loop_time(node, times[i])
		if i == 0:
			# Let the new viewport and materials settle before the first capture.
			await get_tree().process_frame
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		images.append(vp.get_texture().get_image())
		progress.emit(i + 1, times.size())

	vp.queue_free()
	OS.low_processor_usage_mode = was_low_processor
	return images


## Convenience: `frames` evenly spaced loop times, t = i / frames.
static func loop_times(frames: int) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	for i in frames:
		times.append(float(i) / float(frames))
	return times
