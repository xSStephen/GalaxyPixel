@tool
class_name PixelGenSheetLayout
extends Resource
## How frames are laid out in a sprite sheet. Frame i goes to column i % columns,
## row i / columns, with `margin` pixels around and between frames.
## Never change these defaults: saved assets leave default values out.

const MAX_SIZE := 16384

@export_range(1, 1000) var columns := 50
@export_range(1, 1000) var rows := 3
@export_range(0, 64) var margin := 0
## Arkerion finds the frame size as gcd(sheet width, sheet height), so its sheets
## need square frames, no margin, and columns/rows with no common factor.
@export var arkerion_compatible := false


## Arkerion's planet sheets: 50 x 3 frames, one 15 s loop in game.
static func arkerion_planet() -> PixelGenSheetLayout:
	var l := PixelGenSheetLayout.new()
	l.columns = 50
	l.rows = 3
	l.margin = 0
	l.arkerion_compatible = true
	return l


static func grid(cols: int, row_count: int, pixel_margin := 0) -> PixelGenSheetLayout:
	var l := PixelGenSheetLayout.new()
	l.columns = cols
	l.rows = row_count
	l.margin = pixel_margin
	return l


func frame_count() -> int:
	return columns * rows


func sheet_size(frame: Vector2i) -> Vector2i:
	return Vector2i(frame.x * columns + (columns + 1) * margin, frame.y * rows + (rows + 1) * margin)


func frame_position(index: int, frame: Vector2i) -> Vector2i:
	var col := index % columns
	var row := index / columns
	return Vector2i(col * frame.x + (col + 1) * margin, row * frame.y + (row + 1) * margin)


## Empty if a sheet of `frame`-sized frames is valid, otherwise why not.
func check(frame: Vector2i) -> String:
	var size := sheet_size(frame)
	if size.x > MAX_SIZE or size.y > MAX_SIZE:
		return "sheet would be %dx%d, over Godot's %d px limit" % [size.x, size.y, MAX_SIZE]
	if arkerion_compatible:
		if frame.x != frame.y:
			return "Arkerion needs square frames, got %dx%d" % [frame.x, frame.y]
		if margin != 0:
			return "Arkerion sheets can't have a margin"
		if _gcd(columns, rows) != 1:
			return "Arkerion would misread %dx%d frames (columns and rows share a factor)" % [columns, rows]
	return ""


static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a
