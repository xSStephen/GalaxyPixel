@tool
extends PixelGenPaletteRecipe
## Colour recipe for Nebula: gas bright -> faint, a second gas, dust, stars.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.0, 1.0)
	var other := fposmod(hue + rng.range_f(0.12, 0.3) * (1.0 if rng.next_u32() % 2 else -1.0), 1.0)
	var cols := PackedColorArray()
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(hue + t * 0.05, 1.0), 0.3 + t * 0.4, 0.98 - t * 0.6))
	cols.append(Color.from_hsv(other, 0.6, 0.75))
	cols.append(Color.from_hsv(hue, 0.5, 0.12))
	cols.append(Color.from_hsv(hue, 0.08, 1.0))
	return cols
