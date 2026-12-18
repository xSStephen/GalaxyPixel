@tool
class_name PixelGenAsset
extends Resource
## One exported file and everything needed to make it again. Saved next to the
## export as "<file>.pixelgen.tres"; re-baking renders this again.
## Never change these defaults: saved assets leave default values out.

enum Kind {
	PNG, ## One frame at `time`.
	SHEET, ## A loop laid out by `layout`.
	GIF, ## A loop of `gif_frames` frames.
}

@export var params: PixelGenParams
@export var kind := Kind.SHEET
## File name without extension, e.g. "planet_21".
@export var file_name := ""
## Loop position for PNG exports, 0..1.
@export var time := 0.0
@export var layout: PixelGenSheetLayout
@export var gif_frames := 60
## Seconds per GIF frame.
@export var gif_frame_delay := 0.05
## Also write a SpriteFrames .tres next to a sheet (only for res:// folders).
@export var sprite_frames := false
## SpriteFrames playback speed. 10 fps x 150 frames = Arkerion's 15 s planet loop.
@export var fps := 10.0


func extension() -> String:
	return "gif" if kind == Kind.GIF else "png"


func output_file() -> String:
	return "%s.%s" % [file_name, extension()]


func preset_file() -> String:
	return output_file() + ".pixelgen.tres"
