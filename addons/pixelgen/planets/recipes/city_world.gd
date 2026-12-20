@tool
extends PixelGenPaletteRecipe
## Colour recipe for City world: city by day, roads, parks, the dark side and its lights.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var stone := rng.range_f(0.0, 1.0)
	var park := rng.range_f(0.22, 0.45)
	var warm := rng.range_f(0.08, 0.16)
	var cool := rng.range_f(0.45, 0.6) if rng.next_u32() % 2 else rng.range_f(0.8, 0.95)
	return PackedColorArray([
		Color.from_hsv(stone, 0.1, 0.85), Color.from_hsv(stone, 0.14, 0.62), Color.from_hsv(stone, 0.2, 0.4),
		Color.from_hsv(stone, 0.2, 0.25),
		Color.from_hsv(park, 0.5, 0.5),
		Color.from_hsv(stone + 0.6, 0.35, 0.12),
		Color.from_hsv(warm, 0.55, 1.0), Color.from_hsv(cool, 0.45, 1.0),
	])
