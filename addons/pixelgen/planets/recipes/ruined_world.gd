@tool
extends PixelGenPaletteRecipe
## Colour recipe for Ruined world: ash-grey ruins, dark roads, scorched districts, fires at night.


func generate(rng: PixelGenSeedStream) -> PackedColorArray:
	var ash := rng.range_f(0.0, 1.0)
	var fire := rng.range_f(0.02, 0.09)
	return PackedColorArray([
		Color.from_hsv(ash, 0.06, 0.62), Color.from_hsv(ash, 0.08, 0.42), Color.from_hsv(ash, 0.1, 0.25),
		Color.from_hsv(ash, 0.12, 0.14),
		Color.from_hsv(rng.range_f(0.03, 0.1), 0.35, 0.2), # scorched
		Color.from_hsv(ash, 0.2, 0.07),
		Color.from_hsv(fire + 0.04, 0.75, 1.0), Color.from_hsv(fire, 0.85, 0.8),
	])
