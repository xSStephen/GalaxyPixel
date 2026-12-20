@tool
extends PixelGenPaletteRecipe
## Colour recipe for Desert: warm sand from light to dark, and a thin pale haze.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var hue := rng.range_f(0.03, 0.13)
	var sat := rng.range_f(0.35, 0.65)
	var cols := PackedColorArray()
	for i in 5:
		var t := i / 4.0
		cols.append(Color.from_hsv(fposmod(hue - t * 0.06, 1.0), sat + t * 0.15, 0.95 - t * 0.68))
	for i in 4:
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(hue + 0.02, 1.0), 0.12 + t * 0.15, 0.97 - t * 0.4))
	return cols
