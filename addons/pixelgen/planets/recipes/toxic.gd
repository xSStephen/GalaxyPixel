@tool
extends PixelGenPaletteRecipe
## Colour recipe for Toxic world: dark ground, glowing acid rivers, sickly haze.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ground := rng.range_f(0.7, 0.95) # purple to magenta-brown
	var acid := rng.range_f(0.17, 0.36) # yellow to green
	var cols := PackedColorArray()
	var land := []
	for i in 3:
		land.append(Color.from_hsv(ground, 0.35 + i * 0.05, 0.42 - i * 0.12))
	cols.append_array(PackedColorArray(land))
	cols.append_array(PackedColorArray([land[1], land[2]])) # craters
	for i in 3:
		cols.append(Color.from_hsv(fposmod(acid + i * 0.04, 1.0), 0.75 + i * 0.08, 1.0 - i * 0.22))
	for i in 4: # haze
		var t := i / 3.0
		cols.append(Color.from_hsv(fposmod(acid - 0.04, 1.0), 0.35 + t * 0.25, 0.9 - t * 0.45))
	return cols
