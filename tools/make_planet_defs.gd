extends SceneTree
## Builds the planet types that are made from code rather than by hand (batches 1 to 14):
## Desert, Ocean and Toxic (layers of existing types with their own colours and
## settings) and the signature types Storm giant, Crystal world and Shattered
## planet (their own shaders). Writes addons/pixelgen/planets/defs/<name>.tres.
##
##   Godot --headless --path . --script res://tools/make_planet_defs.gd

const DEFS := "res://addons/pixelgen/planets/defs/"
const SHADERS := "res://addons/pixelgen/planets/shaders/"
const RECIPES := "res://addons/pixelgen/planets/recipes/"
## The whole type list, in order, by group (see PixelGenRegistry.PLANET_GROUPS).
## Sets sort_order and group of every type, the hand-made ones in defs/ too.
const GROUPS := {
	&"worlds": ["terran_wet", "autumn_world", "jungle_world", "alien_flora", "savanna", "terran_dry", "desert", "canyon_world",
		"islands", "reef_world", "swamp_world", "fungal_world", "ocean", "glowing_sea", "hurricane_world",
		"eyeball_world", "tundra", "iceberg_sea"],
	&"barren": ["no_atmosphere", "iron_world", "ice_moon", "ash_world", "dust_world", "salt_flats", "volcanic_world", "obsidian_world",
		"lava_world", "toxic", "ice_world", "crystal_world", "rogue_planet"],
	&"giants": ["gas_giant_1", "gas_giant_2", "ring_giant", "hot_jupiter", "evaporating_giant", "storm_giant",
		"ice_giant", "pastel_giant"],
	&"small_bodies": ["asteroid", "contact_binary", "rubble_pile", "asteroid_belt", "comet", "shattered_planet", "binary_planets"],
	&"stars": ["protostar", "red_dwarf", "star", "red_giant", "blue_giant", "wolf_rayet", "white_dwarf", "brown_dwarf", "pulsating_star",
		"binary_star", "pulsar", "magnetar", "black_hole", "black_hole_binary"],
	&"artificial": ["city_world", "ruined_world", "orbital_ring_world", "mining_world", "terraforming_world", "chrome_world", "space_station", "habitat_cylinder", "jump_gate",
		"asteroid_base", "dyson_sphere", "ringworld"],
	&"phenomena": ["living_planet", "devoured_planet", "planet_collision", "wormhole", "rift", "quasar",
		"supernova_remnant", "nebula", "dark_nebula", "ion_storm", "einstein_ring", "galaxy", "ring_galaxy",
		"colliding_galaxies"],
}
## Made by hand (not by this script); only their order and group are set here.
const HAND_MADE := ["terran_wet", "terran_dry", "islands", "no_atmosphere", "gas_giant_1", "gas_giant_2", "ice_world",
	"lava_world", "asteroid", "black_hole", "galaxy", "star"]
## The quick types show their own recipe at this seed as their default colours.
const DEFAULT_PALETTE_SEED := 3


func _initialize() -> void:
	var wet := load(DEFS + "terran_wet.tres") as PixelGenPlanetDef
	var dry := load(DEFS + "terran_dry.tres") as PixelGenPlanetDef
	var islands := load(DEFS + "islands.tres") as PixelGenPlanetDef
	var lava := load(DEFS + "lava_world.tres") as PixelGenPlanetDef

	# --- Desert: dry land, a thin haze of cloud --------------------------------------
	var haze := _copy(wet.get_layer("Cloud"))
	haze.seeded_ranges = {"cloud_cover": Vector2(0.6, 0.72)}
	_save("desert", "Desert", [_copy(dry.get_layer("Land")), haze],
		[_bind(["Land"], 5), _bind(["Cloud"], 4)])

	# --- Ocean: water, a few small islands, heavy clouds -----------------------------
	var few_islands := _copy(islands.get_layer("Land"))
	few_islands.seeded_ranges = {"land_cutoff": Vector2(0.67, 0.73)}
	var heavy := _copy(islands.get_layer("Cloud"))
	heavy.seeded_ranges = {"cloud_cover": Vector2(0.47, 0.58)}
	_save("ocean", "Ocean", [_copy(islands.get_layer("Water")), few_islands, heavy],
		[_bind(["Water"], 3), _bind(["Land"], 4), _bind(["Cloud"], 4)])

	# --- Toxic: lava world in acid colours under a sickly haze -----------------------
	var smog := _copy(wet.get_layer("Cloud"))
	smog.seeded_ranges = {"cloud_cover": Vector2(0.5, 0.62)}
	var acid := _copy(lava.get_layer("LavaRivers"))
	acid.seeded_ranges = {"river_cutoff": Vector2(0.55, 0.61)}
	_save("toxic", "Toxic", [_copy(lava.get_layer("Land")), _copy(lava.get_layer("Craters")), acid, smog],
		[_bind(["Land"], 3), _bind(["Craters"], 2), _bind(["LavaRivers"], 3), _bind(["Cloud"], 4)])

	# --- Storm giant -----------------------------------------------------------------------
	var storm := _layer("Storm", "storm_giant", {
		"colors": PackedColorArray([Color("f5e3c3"), Color("e3b483"), Color("c4805a"), Color("8a4d42"), Color("4d2a3a"),
			Color("2a1530"), Color("e8f4ff")]),
	})
	storm.seeded_ranges = {"bands": Vector2(8.0, 15.0), "turbulence": Vector2(0.35, 0.8), "eye_x": Vector2(0.3, 0.7),
		"eye_y": Vector2(0.35, 0.7), "eye_size": Vector2(0.15, 0.26), "eye_swirl": Vector2(3.0, 8.0)}
	_save("storm_giant", "Storm giant", [storm], [_bind(["Storm"], 7)])

	# --- Crystal world ---------------------------------------------------------------------
	var crystal := _layer("Crystal", "crystal_world", {
		"colors": PackedColorArray([Color("c8f4ff"), Color("7fc8e8"), Color("3f78b8"), Color("1d2a5c"), Color("f4fdff"),
			Color("b48ce0")]),
	})
	crystal.seeded_ranges = {"facets": Vector2(30.0, 54.0), "edge_width": Vector2(0.035, 0.07)}
	_save("crystal_world", "Crystal world", [crystal], [_bind(["Crystal"], 6)])

	# --- Shattered planet --------------------------------------------------------------
	var shards := _layer("Shattered", "shattered_planet", {
		"colors": PackedColorArray([Color("8a8494"), Color("575066"), Color("2e2a3c"), Color("ffd27a"), Color("e8642c"),
			Color("fff4d6"), Color("ffb347")]),
	})
	shards.scale = 1.5
	shards.material.set_shader_parameter("planet_scale", 1.5)
	shards.seeded_ranges = {"pieces": Vector2(5.0, 9.0), "spread": Vector2(0.05, 0.09), "debris": Vector2(6.0, 12.0)}
	_save("shattered_planet", "Shattered planet", [shards], [_bind(["Shattered"], 7)], 1.5)

	# --- batch 2 ------------------------------------------------------------------
	var bare := load(DEFS + "no_atmosphere.tres") as PixelGenPlanetDef
	var gas := load(DEFS + "gas_giant_1.tres") as PixelGenPlanetDef

	# Ash world: bare rock, faint ember cracks, grey ash clouds.
	var embers := _copy(lava.get_layer("LavaRivers"))
	embers.seeded_ranges = {"river_cutoff": Vector2(0.64, 0.69)}
	var ash := _copy(wet.get_layer("Cloud"))
	ash.seeded_ranges = {"cloud_cover": Vector2(0.5, 0.62)}
	_save("ash_world", "Ash world", [_copy(bare.get_layer("Ground")), _copy(bare.get_layer("Craters")), embers, ash],
		[_bind(["Ground"], 3), _bind(["Craters"], 2), _bind(["LavaRivers"], 3), _bind(["Cloud"], 4)])

	# Ice giant: Gas giant 1's layers in icy colours.
	_save("ice_giant", "Ice giant", [_copy(gas.get_layer("Cloud")), _copy(gas.get_layer("Cloud2"))],
		[_bind(["Cloud"], 4), _bind(["Cloud2"], 4)])

	var eye := _layer("Surface", "eyeball_world", {"colors": PackedColorArray([Color("ffd59a"), Color("d0643a"),
		Color("6fb860"), Color("3c7348"), Color("2f6c9e"), Color("e4f0f8"), Color("5a6f9a"), Color("ffffff")])})
	eye.seeded_ranges = {"hot_radius": Vector2(0.18, 0.3), "life_width": Vector2(0.14, 0.24), "land_cutoff": Vector2(0.45, 0.58),
		"cloud_cover": Vector2(0.55, 0.65)}
	_save("eyeball_world", "Eyeball world", [eye], [_bind(["Surface"], 8)])

	var flesh := _layer("Flesh", "living_planet", {"colors": PackedColorArray([Color("d98a8a"), Color("a2525e"), Color("62303f"),
		Color("ffe27a"), Color("b8743a"), Color("fff6c8"), Color("2a1020")])})
	flesh.seeded_ranges = {"vein_width": Vector2(0.09, 0.16), "warp": Vector2(0.6, 1.4), "pores": Vector2(0.2, 0.45)}
	_save("living_planet", "Living planet", [flesh], [_bind(["Flesh"], 7)])

	var comet := _layer("Comet", "comet", {"colors": PackedColorArray([Color("d8e4ee"), Color("7d8ea3"), Color("3a4458"),
		Color("eef8ff"), Color("f0c98a"), Color("7fc4ff"), Color("ffffff")])})
	comet.scale = 2.0
	comet.material.set_shader_parameter("planet_scale", 2.0)
	comet.seeded_ranges = {"nucleus": Vector2(0.17, 0.24), "tail_length": Vector2(1.0, 1.3), "tail_width": Vector2(0.3, 0.5),
		"curve": Vector2(-0.5, 0.5)}
	_save("comet", "Comet", [comet], [_bind(["Comet"], 7)], 2.0, PackedStringArray())

	# --- batch 3 ------------------------------------------------------------------
	# Jungle world: Terran wet with more rivers and steamy clouds.
	var canopy := _copy(wet.get_layer("Land"))
	canopy.seeded_ranges = {"river_cutoff": Vector2(0.3, 0.42)}
	var steam := _copy(wet.get_layer("Cloud"))
	steam.seeded_ranges = {"cloud_cover": Vector2(0.38, 0.5)}
	_save("jungle_world", "Jungle world", [canopy, steam], [_bind(["Land"], 6), _bind(["Cloud"], 4)])

	# Hot Jupiter: Gas giant 1's layers, scorched.
	_save("hot_jupiter", "Hot Jupiter", [_copy(gas.get_layer("Cloud")), _copy(gas.get_layer("Cloud2"))],
		[_bind(["Cloud"], 4), _bind(["Cloud2"], 4)])

	var city := _layer("City", "city_world", {"colors": PackedColorArray([Color("d9dce6"), Color("9aa0b4"), Color("5c6178"),
		Color("3a3d4e"), Color("5f8f58"), Color("12142a"), Color("ffd27a"), Color("8fe3ff")])})
	city.seeded_ranges = {"blocks": Vector2(36.0, 60.0), "parks": Vector2(0.1, 0.35), "lights": Vector2(0.4, 0.7)}
	_save("city_world", "City world", [city], [_bind(["City"], 8)])

	var pair := _layer("Binary", "binary_planets", {"colors": PackedColorArray([Color("e8c98a"), Color("c2875a"), Color("8a5040"),
		Color("4f2d34"), Color("bfe0f0"), Color("6f9ec4"), Color("3a527a"), Color("140f1e")])})
	pair.scale = 3.0
	pair.material.set_shader_parameter("planet_scale", 3.0)
	pair.seeded_ranges = {"ratio": Vector2(0.35, 0.65), "gap": Vector2(1.1, 1.35), "tilt": Vector2(0.15, 0.45)}
	_save("binary_planets", "Binary planets", [pair], [_bind(["Binary"], 8)], 3.0, PackedStringArray())

	var pulsar := _layer("Pulsar", "pulsar", {"colors": PackedColorArray([Color("ffffff"), Color("d8f0ff"), Color("8fc8ff"),
		Color("e6f6ff"), Color("5a8fe0"), Color("2a2f6a")])})
	pulsar.scale = 2.5
	pulsar.material.set_shader_parameter("planet_scale", 2.5)
	pulsar.uses_light = false
	pulsar.seeded_ranges = {"axis_tilt": Vector2(0.2, 1.0), "beam_angle": Vector2(0.6, 1.1), "beam_length": Vector2(0.8, 1.15),
		"nebula": Vector2(0.2, 0.7)}
	_save("pulsar", "Pulsar", [pulsar], [_bind(["Pulsar"], 6)], 2.5, PackedStringArray())

	var cloud := _layer("Nebula", "nebula", {"colors": PackedColorArray([Color("ffe3f0"), Color("f08ac0"), Color("a04a9a"),
		Color("4a2a6a"), Color("6ab8e0"), Color("140c20"), Color("ffffff")])})
	cloud.seeded_ranges = {"density": Vector2(0.3, 0.7), "warp": Vector2(1.0, 2.0), "dust": Vector2(0.2, 0.6)}
	_save("nebula", "Nebula", [cloud], [_bind(["Nebula"], 7)], 1.0, PackedStringArray())

	# --- batch 4 ------------------------------------------------------------------
	# Swamp world: Islands with more, mossier land and low fog.
	var marsh := _copy(islands.get_layer("Land"))
	marsh.seeded_ranges = {"land_cutoff": Vector2(0.46, 0.56)}
	var fog := _copy(islands.get_layer("Cloud"))
	fog.seeded_ranges = {"cloud_cover": Vector2(0.5, 0.6)}
	_save("swamp_world", "Swamp world", [_copy(islands.get_layer("Water")), marsh, fog],
		[_bind(["Water"], 3), _bind(["Land"], 4), _bind(["Cloud"], 4)])

	# Red dwarf: the Star's layers in deep reds, with smaller flares.
	var star := load(DEFS + "star.tres") as PixelGenPlanetDef
	var flares := _copy(star.get_layer("StarFlares"))
	flares.material.set_shader_parameter("storm_width", 0.2)
	_save("red_dwarf", "Red dwarf", [_copy(star.get_layer("Blobs")), _copy(star.get_layer("Star")), flares],
		[_bind(["Blobs"], 1), _bind(["Star"], 4), _bind(["StarFlares"], 2)], 2.0, PackedStringArray(["moons"]))

	var belt := _layer("Belt", "asteroid_belt", {"colors": PackedColorArray([Color("c9b8a4"), Color("85705e"), Color("473a36"),
		Color("5a4c4a"), Color("e8f6ff")])})
	belt.scale = 2.0
	belt.material.set_shader_parameter("planet_scale", 2.0)
	belt.seeded_ranges = {"rotation": Vector2(-0.5, 0.5), "inner": Vector2(0.4, 0.6), "flatten": Vector2(0.25, 0.45),
		"rocks": Vector2(28.0, 50.0), "rock_size": Vector2(0.05, 0.08)}
	_save("asteroid_belt", "Asteroid belt", [belt], [_bind(["Belt"], 5)], 2.0, PackedStringArray())

	var hole := _layer("Wormhole", "wormhole", {"colors": PackedColorArray([Color("0a0614"), Color("ffffff"), Color("e8dcff"),
		Color("9a6ae0"), Color("4a2a8a"), Color("f4eaff")])})
	hole.scale = 1.5
	hole.material.set_shader_parameter("planet_scale", 1.5)
	hole.uses_light = false
	hole.seeded_ranges = {"throat": Vector2(0.18, 0.3), "arms": Vector2(2.0, 4.99), "twist": Vector2(2.5, 6.0),
		"flatten": Vector2(0.55, 0.9)}
	_save("wormhole", "Wormhole", [hole], [_bind(["Wormhole"], 6)], 1.5, PackedStringArray())

	var shell := _layer("Shell", "dyson_sphere", {"colors": PackedColorArray([Color("fff8e0"), Color("ffc24a"), Color("c8ccd8"),
		Color("7a8094"), Color("343848"), Color("a0a6b8"), Color("ffe08a")])})
	shell.scale = 1.3
	shell.material.set_shader_parameter("planet_scale", 1.3)
	shell.seeded_ranges = {"panels": Vector2(10.0, 18.99), "built": Vector2(0.45, 0.8)}
	_save("dyson_sphere", "Dyson sphere", [shell], [_bind(["Shell"], 7)], 1.3, PackedStringArray(["moons"]))

	# --- batch 5 ------------------------------------------------------------------
	# Tundra: Ice world's layers, patchier snow, thin cloud.
	var ice := load(DEFS + "ice_world.tres") as PixelGenPlanetDef
	var melt := _copy(ice.get_layer("Lakes"))
	melt.seeded_ranges = {"lake_cutoff": Vector2(0.5, 0.6)}
	var thin := _copy(ice.get_layer("Clouds"))
	thin.seeded_ranges = {"cloud_cover": Vector2(0.58, 0.68)}
	_save("tundra", "Tundra", [_copy(ice.get_layer("Land")), melt, thin],
		[_bind(["Land"], 3), _bind(["Lakes"], 3), _bind(["Clouds"], 4)])

	# Reef world: Islands' layers with small coral atolls in bright shallows.
	var atolls := _copy(islands.get_layer("Land"))
	atolls.seeded_ranges = {"land_cutoff": Vector2(0.57, 0.64)}
	var light_cloud := _copy(islands.get_layer("Cloud"))
	light_cloud.seeded_ranges = {"cloud_cover": Vector2(0.55, 0.65)}
	_save("reef_world", "Reef world", [_copy(islands.get_layer("Water")), atolls, light_cloud],
		[_bind(["Water"], 3), _bind(["Land"], 4), _bind(["Cloud"], 4)])

	var volcano := _layer("Volcanic", "volcanic_world", {"colors": PackedColorArray([Color("6e6470"), Color("443c4a"), Color("221c28"),
		Color("ffd06a"), Color("e5482c"), Color("a49aa4"), Color("5a505e")])})
	volcano.scale = 1.3
	volcano.material.set_shader_parameter("planet_scale", 1.3)
	volcano.seeded_ranges = {"lava": Vector2(0.025, 0.045), "volcanoes": Vector2(3.0, 7.99), "plume_height": Vector2(0.12, 0.2)}
	_save("volcanic_world", "Volcanic world", [volcano], [_bind(["Volcanic"], 7)], 1.3)

	var chrome := _layer("Chrome", "chrome_world", {"colors": PackedColorArray([Color("ffffff"), Color("dfe6f0"), Color("8a94a8"),
		Color("3c4256"), Color("6a5a4c"), Color("23262f"), Color("f4f8ff")])})
	chrome.seeded_ranges = {"seams": Vector2(4.0, 12.99), "horizon": Vector2(-0.15, 0.2), "stars": Vector2(0.2, 0.6)}
	_save("chrome_world", "Chrome world", [chrome], [_bind(["Chrome"], 7)])

	var ring := _layer("Ringworld", "ringworld", {"colors": PackedColorArray([Color("fffbe8"), Color("ffd27a"), Color("7fbf6a"),
		Color("4a8050"), Color("3c78b0"), Color("9aa0b0"), Color("3a3e4c")])})
	ring.uses_light = false
	ring.seeded_ranges = {"rotation": Vector2(-0.4, 0.4), "tilt": Vector2(0.3, 0.6), "band": Vector2(0.05, 0.09),
		"shades": Vector2(4.0, 8.99), "sea": Vector2(0.4, 0.55)}
	_save("ringworld", "Ringworld", [ring], [_bind(["Ringworld"], 7)], 1.0, PackedStringArray())

	var feast := _layer("Devoured", "devoured_planet", {"colors": PackedColorArray([Color("06030c"), Color("fff6e0"),
		Color("fff0c0"), Color("ffb040"), Color("b0402a"), Color("9a8e86"), Color("62585a"), Color("322a30")])})
	feast.scale = 3.0
	feast.material.set_shader_parameter("planet_scale", 3.0)
	feast.seeded_ranges = {"rotation": Vector2(-0.3, 0.3), "hole": Vector2(0.18, 0.26), "flatten": Vector2(0.22, 0.38),
		"tear": Vector2(0.18, 0.32)}
	_save("devoured_planet", "Devoured planet", [feast], [_bind(["Devoured"], 8)], 3.0, PackedStringArray())

	# --- batch 6 ------------------------------------------------------------------
	# Savanna: Terran dry's land in grass colours, with light cloud.
	var plains := _copy(wet.get_layer("Cloud"))
	plains.seeded_ranges = {"cloud_cover": Vector2(0.55, 0.66)}
	_save("savanna", "Savanna", [_copy(dry.get_layer("Land")), plains], [_bind(["Land"], 5), _bind(["Cloud"], 4)])

	# Brown dwarf: Gas giant 2's bands without the ring, dim and warm.
	var gg2 := load(DEFS + "gas_giant_2.tres") as PixelGenPlanetDef
	_save("brown_dwarf", "Brown dwarf", [_copy(gg2.get_layer("GasLayers"))],
		[_bind(["GasLayers"], 3), _bind(["GasLayers"], 3, &"dark_colors")], 1.0, PackedStringArray(["halo", "moons"]))

	var moon := _layer("Ice", "ice_moon", {"colors": PackedColorArray([Color("f4f0e8"), Color("c8c0b4"), Color("7a7480"),
		Color("b06a48"), Color("6a3a30"), Color("6ae0ff")])})
	moon.seeded_ranges = {"cracks": Vector2(3.0, 7.99), "crack_width": Vector2(0.025, 0.05), "glow": Vector2(0.15, 0.5),
		"craters": Vector2(0.1, 0.5)}
	_save("ice_moon", "Ice moon", [moon], [_bind(["Ice"], 6)])

	var pair_stars := _layer("Binary", "binary_star", {"colors": PackedColorArray([Color("ffd29a"), Color("e07a3c"),
		Color("f4fbff"), Color("8ac8ff"), Color("ffc890"), Color("d0683a"), Color("bfe4ff")])})
	pair_stars.scale = 3.0
	pair_stars.material.set_shader_parameter("planet_scale", 3.0)
	pair_stars.uses_light = false
	pair_stars.seeded_ranges = {"ratio": Vector2(0.22, 0.4), "gap": Vector2(1.3, 1.7), "tilt": Vector2(0.2, 0.4)}
	_save("binary_star", "Binary star", [pair_stars], [_bind(["Binary"], 7)], 3.0, PackedStringArray())

	var station := _layer("Station", "space_station", {"colors": PackedColorArray([Color("e4e8f0"), Color("9aa2b4"), Color("4a5064"),
		Color("ffd88a"), Color("ff4a4a"), Color("3a62a8")])})
	station.seeded_ranges = {"rotation": Vector2(-0.4, 0.4), "flatten": Vector2(0.35, 0.6), "spokes": Vector2(3.0, 6.99),
		"windows": Vector2(0.3, 0.7)}
	_save("space_station", "Space station", [station], [_bind(["Station"], 6)], 1.0, PackedStringArray())

	var remnant := _layer("Remnant", "supernova_remnant", {"colors": PackedColorArray([Color("ffd8c0"), Color("e86a5a"),
		Color("6ab8ff"), Color("6a2a4a"), Color("e8f6ff")])})
	remnant.uses_light = false
	remnant.seeded_ranges = {"radius": Vector2(0.3, 0.38), "thickness": Vector2(0.07, 0.12), "tangle": Vector2(0.6, 1.4),
		"squash": Vector2(0.75, 1.0)}
	_save("supernova_remnant", "Supernova remnant", [remnant], [_bind(["Remnant"], 5)], 1.0, PackedStringArray())

	# --- batch 7 ------------------------------------------------------------------
	# Autumn world: Terran wet in reds, oranges and golds.
	_save("autumn_world", "Autumn world", [_copy(wet.get_layer("Land")), _copy(wet.get_layer("Cloud"))],
		[_bind(["Land"], 6), _bind(["Cloud"], 4)])

	# Blue giant: the Star's layers, blue-white, with big flares.
	var big_flares := _copy(star.get_layer("StarFlares"))
	big_flares.material.set_shader_parameter("storm_width", 0.42)
	_save("blue_giant", "Blue giant", [_copy(star.get_layer("Blobs")), _copy(star.get_layer("Star")), big_flares],
		[_bind(["Blobs"], 1), _bind(["Star"], 4), _bind(["StarFlares"], 2)], 2.0, PackedStringArray(["moons", "shield"]))

	var rogue := _layer("Rogue", "rogue_planet", {"colors": PackedColorArray([Color("9ab4e8"), Color("2a2c3e"), Color("1a1a28"),
		Color("0e0d16"), Color("e8f4ff"), Color("a03a2a")])})
	rogue.seeded_ranges = {"rim": Vector2(0.08, 0.16), "frost": Vector2(0.2, 0.6), "heat": Vector2(0.012, 0.035)}
	_save("rogue_planet", "Rogue planet", [rogue], [_bind(["Rogue"], 6)])

	var base := _layer("Base", "asteroid_base", {"colors": PackedColorArray([Color("b8aa9a"), Color("766a62"), Color("3e3640"),
		Color("8ad8ff"), Color("ffe6a0"), Color("ffb24a"), Color("c8ccd6")])})
	base.scale = 1.2
	base.material.set_shader_parameter("planet_scale", 1.2)
	base.seeded_ranges = {"lumpiness": Vector2(0.15, 0.3), "domes": Vector2(2.0, 4.99), "dome_size": Vector2(0.1, 0.18),
		"lights": Vector2(0.3, 0.7)}
	_save("asteroid_base", "Asteroid base", [base], [_bind(["Base"], 7)], 1.2, PackedStringArray(["shield", "moons"]))

	var quasar := _layer("Quasar", "quasar", {"colors": PackedColorArray([Color("ffffff"), Color("d8ecff"), Color("fff4d0"),
		Color("ffb040"), Color("b04a3a"), Color("bfe8ff"), Color("4a7ad8")])})
	quasar.scale = 2.5
	quasar.material.set_shader_parameter("planet_scale", 2.5)
	quasar.uses_light = false
	quasar.seeded_ranges = {"rotation": Vector2(0.2, 1.0), "flatten": Vector2(0.2, 0.36), "jet_length": Vector2(0.9, 1.15),
		"knots": Vector2(3.0, 6.99)}
	_save("quasar", "Quasar", [quasar], [_bind(["Quasar"], 7)], 2.5, PackedStringArray())

	# --- batch 8 ------------------------------------------------------------------
	# Alien flora: Terran wet in purples, teals and magentas.
	_save("alien_flora", "Alien flora", [_copy(wet.get_layer("Land")), _copy(wet.get_layer("Cloud"))],
		[_bind(["Land"], 6), _bind(["Cloud"], 4)])

	var fungi := _layer("Fungi", "fungal_world", {"colors": PackedColorArray([Color("5a4a5e"), Color("2e2434"),
		Color("e0784a"), Color("c8a8e0"), Color("ffe0c8"), Color("6affc8"), Color("e8d8f0")])})
	fungi.seeded_ranges = {"caps": Vector2(3.0, 5.99), "cap_size": Vector2(0.3, 0.45), "spores": Vector2(0.2, 0.6)}
	_save("fungal_world", "Fungal world", [fungi], [_bind(["Fungi"], 7)])

	var dwarf := _layer("Dwarf", "white_dwarf", {"colors": PackedColorArray([Color("ffffff"), Color("d8ecff"), Color("ff7a8a"),
		Color("3a8aa8"), Color("ffc8d8"), Color("2a3a5a")])})
	dwarf.uses_light = false
	dwarf.seeded_ranges = {"rotation": Vector2(-0.6, 0.6), "lobe_size": Vector2(0.18, 0.26), "waist": Vector2(0.1, 0.4),
		"ring": Vector2(0.3, 0.9)}
	_save("white_dwarf", "White dwarf", [dwarf], [_bind(["Dwarf"], 6)], 1.0, PackedStringArray())

	var mine := _layer("Mine", "mining_world", {"colors": PackedColorArray([Color("b49a7a"), Color("7a6450"), Color("3e3230"),
		Color("d8c8a8"), Color("e8b030"), Color("ffb84a"), Color("6ad0c8")])})
	mine.seeded_ranges = {"pits": Vector2(0.35, 0.65), "terraces": Vector2(3.0, 6.99), "ore": Vector2(0.015, 0.04)}
	_save("mining_world", "Mining world", [mine], [_bind(["Mine"], 7)])

	var rift := _layer("Rift", "rift", {"colors": PackedColorArray([Color("f4e8ff"), Color("b05aff"), Color("4a2a8a"),
		Color("140a24"), Color("8a8494"), Color("ffd8ff")])})
	rift.uses_light = false
	rift.seeded_ranges = {"rotation": Vector2(-0.6, 0.6), "width": Vector2(0.15, 0.24), "jagged": Vector2(0.04, 0.08),
		"shards": Vector2(4.0, 9.99)}
	_save("rift", "Rift", [rift], [_bind(["Rift"], 6)], 1.0, PackedStringArray())

	var ion := _layer("Storm", "ion_storm", {"colors": PackedColorArray([Color("8ab8ff"), Color("4a6ad0"), Color("24306a"),
		Color("f4faff"), Color("a8d0ff")])})
	ion.seeded_ranges = {"density": Vector2(0.4, 0.7), "churn": Vector2(0.08, 0.16), "bolts": Vector2(2.0, 4.99)}
	_save("ion_storm", "Ion storm", [ion], [_bind(["Storm"], 5)], 1.0, PackedStringArray())

	# --- batch 9 ------------------------------------------------------------------
	# Dust world: Terran dry's ground under a heavy, dusty storm.
	var storm_dust := _copy(wet.get_layer("Cloud"))
	storm_dust.seeded_ranges = {"cloud_cover": Vector2(0.28, 0.4)}
	_save("dust_world", "Dust world", [_copy(dry.get_layer("Land")), storm_dust], [_bind(["Land"], 5), _bind(["Cloud"], 4)])

	var boiling := _layer("Giant", "evaporating_giant", {"colors": PackedColorArray([Color("f4d8a8"), Color("d89a6a"),
		Color("a05a4a"), Color("5a3040"), Color("fff0c8"), Color("9ad0ff"), Color("4a6ab0")])})
	boiling.scale = 2.0
	boiling.material.set_shader_parameter("planet_scale", 2.0)
	boiling.seeded_ranges = {"bands": Vector2(6.0, 12.0), "tail_length": Vector2(0.6, 0.9), "tail_width": Vector2(0.4, 0.8)}
	_save("evaporating_giant", "Evaporating giant", [boiling], [_bind(["Giant"], 7)], 2.0, PackedStringArray(["moons", "aurora"]))

	var rubble := _layer("Rubble", "rubble_pile", {"colors": PackedColorArray([Color("bcae9c"), Color("7a6c62"), Color("3e3438"),
		Color("6a5e58")])})
	rubble.scale = 1.2
	rubble.material.set_shader_parameter("planet_scale", 1.2)
	rubble.seeded_ranges = {"rotation": Vector2(-0.5, 0.5), "boulders": Vector2(7.0, 13.99), "spread": Vector2(0.24, 0.34),
		"boulder_size": Vector2(0.14, 0.21)}
	_save("rubble_pile", "Rubble pile", [rubble], [_bind(["Rubble"], 4)], 1.2, PackedStringArray())

	var pulse := _layer("Star", "pulsating_star", {"colors": PackedColorArray([Color("fff8e8"), Color("ffd890"),
		Color("ff9a5a"), Color("c0402a"), Color("ffb070")])})
	pulse.scale = 1.5
	pulse.material.set_shader_parameter("planet_scale", 1.5)
	pulse.uses_light = false
	pulse.seeded_ranges = {"swing": Vector2(0.1, 0.22), "glow": Vector2(0.1, 0.22)}
	_save("pulsating_star", "Pulsating star", [pulse], [_bind(["Star"], 5)], 1.5, PackedStringArray(["moons"]))

	var terra := _layer("Terra", "terraforming_world", {"colors": PackedColorArray([Color("c07a58"), Color("6e3a34"),
		Color("6ab060"), Color("3a6a48"), Color("3a7ab8"), Color("8affe8"), Color("f4f8ff")])})
	terra.seeded_ranges = {"progress": Vector2(-0.3, 0.3), "front_lon": Vector2(0.0, 6.28), "front_tilt": Vector2(-0.8, 0.8),
		"sea": Vector2(0.38, 0.52)}
	_save("terraforming_world", "Terraforming world", [terra], [_bind(["Terra"], 7)])

	# --- batch 10 -----------------------------------------------------------------
	# Iron world: No atmosphere's ground and craters, in rust and steel.
	_save("iron_world", "Iron world", [_copy(bare.get_layer("Ground")), _copy(bare.get_layer("Craters"))],
		[_bind(["Ground"], 3), _bind(["Craters"], 2)])

	var cyclones := _layer("Surface", "hurricane_world", {"colors": PackedColorArray([Color("3a8ac8"), Color("1e4a8a"),
		Color("6aa85a"), Color("3a6a42"), Color("f8fbff"), Color("aab8c8"), Color("142a48")])})
	cyclones.seeded_ranges = {"land": Vector2(0.5, 0.6), "storms": Vector2(2.0, 4.99), "storm_size": Vector2(0.35, 0.55),
		"arms": Vector2(1.0, 3.99)}
	_save("hurricane_world", "Hurricane world", [cyclones], [_bind(["Surface"], 7)])

	var ringed := _layer("Giant", "ring_giant", {"colors": PackedColorArray([Color("f0dcb0"), Color("c8a070"), Color("8a6048"),
		Color("e8dcc8"), Color("b8a88e"), Color("7a6a5a"), Color("2a2230")])})
	ringed.scale = 3.0
	ringed.material.set_shader_parameter("planet_scale", 3.0)
	ringed.seeded_ranges = {"rotation": Vector2(0.15, 0.55), "flatten": Vector2(0.18, 0.34), "inner": Vector2(0.6, 0.72),
		"outer": Vector2(1.15, 1.4), "gaps": Vector2(0.3, 0.6)}
	_save("ring_giant", "Ring giant", [ringed], [_bind(["Giant"], 7)], 3.0, PackedStringArray(["halo", "moons", "aurora", "shield"]))

	var wr := _layer("Star", "wolf_rayet", {"colors": PackedColorArray([Color("ffffff"), Color("bfe0ff"), Color("ff9ab8"),
		Color("a04a7a"), Color("8ab0e0")])})
	wr.scale = 2.5
	wr.material.set_shader_parameter("planet_scale", 2.5)
	wr.uses_light = false
	wr.seeded_ranges = {"shells": Vector2(2.0, 4.99), "clumps": Vector2(3.0, 9.99), "wind": Vector2(0.3, 0.7),
		"squash": Vector2(0.75, 1.0)}
	_save("wolf_rayet", "Wolf-Rayet star", [wr], [_bind(["Star"], 5)], 2.5, PackedStringArray())

	var gate := _layer("Gate", "jump_gate", {"colors": PackedColorArray([Color("c8ccd8"), Color("5a6070"), Color("ffb84a"),
		Color("e8faff"), Color("6ad0ff"), Color("2a5aa8")])})
	gate.uses_light = false
	gate.seeded_ranges = {"rotation": Vector2(-0.3, 0.3), "flatten": Vector2(0.45, 0.8), "segments": Vector2(8.0, 16.99),
		"ripples": Vector2(2.0, 4.99)}
	_save("jump_gate", "Jump gate", [gate], [_bind(["Gate"], 6)], 1.0, PackedStringArray())

	var crash := _layer("Collision", "planet_collision", {"colors": PackedColorArray([Color("8aa4c0"), Color("3e4c68"),
		Color("c09a7a"), Color("6a4a3e"), Color("ffe08a"), Color("e05a2a"), Color("7a6a68")])})
	crash.scale = 2.0
	crash.material.set_shader_parameter("planet_scale", 2.0)
	crash.seeded_ranges = {"rotation": Vector2(-0.5, 0.5), "ratio": Vector2(0.35, 0.6), "overlap": Vector2(0.1, 0.25),
		"fan": Vector2(0.6, 1.2)}
	_save("planet_collision", "Planet collision", [crash], [_bind(["Collision"], 7)], 2.0, PackedStringArray())

	# --- batch 11 -----------------------------------------------------------------
	# Red giant: the Star's layers, swollen and orange-red.
	_save("red_giant", "Red giant", [_copy(star.get_layer("Blobs")), _copy(star.get_layer("Star")), _copy(star.get_layer("StarFlares"))],
		[_bind(["Blobs"], 1), _bind(["Star"], 4), _bind(["StarFlares"], 2)], 2.0, PackedStringArray(["moons"]))

	var canyon := _layer("Canyons", "canyon_world", {"colors": PackedColorArray([Color("e0a878"), Color("a0603e"), Color("c8704a"),
		Color("b89070"), Color("5a2e2a"), Color("4aa0b8"), Color("f0d0b0")])})
	canyon.seeded_ranges = {"canyon_width": Vector2(0.05, 0.09), "strata": Vector2(3.0, 5.99), "river": Vector2(0.08, 0.2)}
	_save("canyon_world", "Canyon world", [canyon], [_bind(["Canyons"], 7)])

	var peanut := _layer("Rock", "contact_binary", {"colors": PackedColorArray([Color("c8b8a4"), Color("85766a"), Color("4a3e3e"),
		Color("2a2228")])})
	peanut.scale = 1.2
	peanut.material.set_shader_parameter("planet_scale", 1.2)
	peanut.seeded_ranges = {"ratio": Vector2(0.6, 0.95), "neck": Vector2(0.05, 0.12), "lumpiness": Vector2(0.06, 0.18),
		"craters": Vector2(0.2, 0.6)}
	_save("contact_binary", "Contact binary", [peanut], [_bind(["Rock"], 4)], 1.2, PackedStringArray(["moons"]))

	var orbital := _layer("World", "orbital_ring_world", {"colors": PackedColorArray([Color("3a7ab8"), Color("6aa860"),
		Color("3a6a48"), Color("f4f8ff"), Color("d8dce8"), Color("6a7080"), Color("ffc85a")])})
	orbital.scale = 1.5
	orbital.material.set_shader_parameter("planet_scale", 1.5)
	orbital.seeded_ranges = {"rotation": Vector2(-0.4, 0.4), "tilt": Vector2(0.2, 0.5), "ring_radius": Vector2(1.2, 1.4),
		"elevators": Vector2(3.0, 5.99), "land": Vector2(0.45, 0.55)}
	_save("orbital_ring_world", "Orbital ring world", [orbital], [_bind(["World"], 7)], 1.5, PackedStringArray(["halo", "moons", "aurora", "shield"]))

	var lens := _layer("Lens", "einstein_ring", {"colors": PackedColorArray([Color("fff4d8"), Color("c89a5a"), Color("e8f4ff"),
		Color("6ab0ff"), Color("2a4a9a"), Color("ffffff")])})
	lens.uses_light = false
	lens.seeded_ranges = {"rotation": Vector2(0.0, 6.28), "radius": Vector2(0.26, 0.36), "squash": Vector2(0.75, 1.0),
		"arcs": Vector2(1.0, 3.99), "gaps": Vector2(0.15, 0.4)}
	_save("einstein_ring", "Einstein ring", [lens], [_bind(["Lens"], 6)], 1.0, PackedStringArray())

	# --- batch 12 -----------------------------------------------------------------
	# Ruined world: City world's shader, burnt out, with fires where the lights were.
	var city_def := load(DEFS + "city_world.tres") as PixelGenPlanetDef
	var ruins := _copy(city_def.get_layer("City"))
	ruins.seeded_ranges = {"blocks": Vector2(36.0, 60.0), "parks": Vector2(0.3, 0.55), "lights": Vector2(0.2, 0.4)}
	_save("ruined_world", "Ruined world", [ruins], [_bind(["City"], 8)])

	var sea := _layer("Sea", "glowing_sea", {"colors": PackedColorArray([Color("2a6aa8"), Color("102a58"), Color("8aa868"),
		Color("3a5a40"), Color("f4f8ff"), Color("8affe0"), Color("2aa8a0")])})
	sea.seeded_ranges = {"islands": Vector2(0.62, 0.7), "glow": Vector2(0.5, 0.8), "swirl": Vector2(1.0, 2.2)}
	_save("glowing_sea", "Glowing sea", [sea], [_bind(["Sea"], 7)])

	var salt := _layer("Salt", "salt_flats", {"colors": PackedColorArray([Color("f8f4ee"), Color("c8c0b8"), Color("9a8e88"),
		Color("e8909a"), Color("6ac8c0"), Color("7a5a48")])})
	salt.seeded_ranges = {"cells": Vector2(4.0, 7.99), "pools": Vector2(0.08, 0.25), "mud": Vector2(0.2, 0.5)}
	_save("salt_flats", "Salt flats", [salt], [_bind(["Salt"], 6)])

	var mag := _layer("Magnetar", "magnetar", {"colors": PackedColorArray([Color("ffffff"), Color("d0e8ff"), Color("c8f0ff"),
		Color("5a8ae0"), Color("ffc890")])})
	mag.scale = 2.5
	mag.material.set_shader_parameter("planet_scale", 2.5)
	mag.uses_light = false
	mag.seeded_ranges = {"rotation": Vector2(-0.6, 0.6), "loops": Vector2(3.0, 5.99), "reach": Vector2(0.8, 1.15),
		"axis_tilt": Vector2(0.2, 0.6)}
	_save("magnetar", "Magnetar", [mag], [_bind(["Magnetar"], 5)], 2.5, PackedStringArray())

	var pair_holes := _layer("Binary", "black_hole_binary", {"colors": PackedColorArray([Color("06030c"), Color("fff4e0"),
		Color("fff0c8"), Color("ffa840"), Color("9a3a2a"), Color("6a7ac8")])})
	pair_holes.scale = 2.5
	pair_holes.material.set_shader_parameter("planet_scale", 2.5)
	pair_holes.uses_light = false
	pair_holes.seeded_ranges = {"rotation": Vector2(-0.4, 0.4), "separation": Vector2(0.5, 0.68), "tilt": Vector2(0.28, 0.45),
		"hole": Vector2(0.1, 0.13)}
	_save("black_hole_binary", "Black hole binary", [pair_holes], [_bind(["Binary"], 6)], 2.5, PackedStringArray())

	# --- batch 13 -----------------------------------------------------------------
	# Pastel giant: Gas giant 2's bands without the ring, in soft candy colours.
	_save("pastel_giant", "Pastel giant", [_copy(gg2.get_layer("GasLayers"))],
		[_bind(["GasLayers"], 3), _bind(["GasLayers"], 3, &"dark_colors")], 1.0, PackedStringArray(["halo", "rings", "moons", "aurora", "shield"]))

	var bergs := _layer("Sea", "iceberg_sea", {"colors": PackedColorArray([Color("3a7aa8"), Color("163a68"), Color("f4fbff"),
		Color("a8c8e0"), Color("c8e8ff"), Color("f0f6ff")])})
	bergs.seeded_ranges = {"caps": Vector2(0.74, 0.86), "bergs": Vector2(0.15, 0.35), "berg_cells": Vector2(5.0, 8.99)}
	_save("iceberg_sea", "Iceberg sea", [bergs], [_bind(["Sea"], 6)])

	var glass := _layer("Glass", "obsidian_world", {"colors": PackedColorArray([Color("0e0c16"), Color("24223a"), Color("f0f0ff"),
		Color("6a6aa0"), Color("ff9a4a"), Color("b0301e")])})
	glass.seeded_ranges = {"shine": Vector2(0.965, 0.985), "veins": Vector2(0.015, 0.035), "facets": Vector2(0.3, 0.7)}
	_save("obsidian_world", "Obsidian world", [glass], [_bind(["Glass"], 6)])

	var young := _layer("Protostar", "protostar", {"colors": PackedColorArray([Color("fff4e0"), Color("e08ab0"), Color("6a3a7a"),
		Color("140c14"), Color("c8784a"), Color("a8d8ff")])})
	young.scale = 2.0
	young.material.set_shader_parameter("planet_scale", 2.0)
	young.uses_light = false
	young.seeded_ranges = {"rotation": Vector2(-0.5, 0.5), "disk_width": Vector2(0.4, 0.55), "lobes": Vector2(0.3, 0.5),
		"jet_length": Vector2(0.75, 0.95)}
	_save("protostar", "Protostar", [young], [_bind(["Protostar"], 6)], 2.0, PackedStringArray())

	var cylinder := _layer("Habitat", "habitat_cylinder", {"colors": PackedColorArray([Color("7ab868"), Color("3e6a48"),
		Color("c8f0ff"), Color("24346a"), Color("dce0ea"), Color("6a7082"), Color("ff6a4a")])})
	cylinder.seeded_ranges = {"rotation": Vector2(0.2, 0.9), "length_": Vector2(0.65, 0.85), "radius": Vector2(0.13, 0.2),
		"strips": Vector2(2.0, 3.99)}
	_save("habitat_cylinder", "Habitat cylinder", [cylinder], [_bind(["Habitat"], 7)], 1.0, PackedStringArray())

	var bok := _layer("Nebula", "dark_nebula", {"colors": PackedColorArray([Color("ffd8c8"), Color("e8708a"), Color("7a3a6a"),
		Color("0c0610"), Color("ffe8d8"), Color("ffffff")])})
	bok.seeded_ranges = {"rotation": Vector2(0.0, 6.28), "glow": Vector2(0.4, 0.8), "dust": Vector2(0.42, 0.58)}
	_save("dark_nebula", "Dark nebula", [bok], [_bind(["Nebula"], 6)], 1.0, PackedStringArray())

	var ring_gal := _layer("Galaxy", "ring_galaxy", {"colors": PackedColorArray([Color("fff4d8"), Color("e8b860"), Color("e8f4ff"),
		Color("6ab0ff"), Color("3a5aa8"), Color("1c2450"), Color("ffffff")])})
	ring_gal.seeded_ranges = {"rotation": Vector2(0.0, 6.28), "tilt": Vector2(1.3, 2.2), "ring_radius": Vector2(0.3, 0.4),
		"ring_width": Vector2(0.04, 0.08), "core_radius": Vector2(0.06, 0.11), "offset": Vector2(0.0, 0.06),
		"spokes": Vector2(0.0, 7.99), "clusters": Vector2(0.3, 0.7)}
	_save("ring_galaxy", "Ring galaxy", [ring_gal], [_bind(["Galaxy"], 7)], 1.0, PackedStringArray())

	var merger := _layer("Galaxy", "colliding_galaxies", {"colors": PackedColorArray([Color("fffaf0"), Color("ffe8b0"),
		Color("d8a868"), Color("8a6a5a"), Color("3a2c40"), Color("ff6ab0"), Color("ffffff")])})
	merger.seeded_ranges = {"rotation": Vector2(0.0, 6.28), "separation": Vector2(0.09, 0.15), "curl": Vector2(3.0, 6.0),
		"tail_length": Vector2(0.3, 0.45), "tail_width": Vector2(0.25, 0.45), "imbalance": Vector2(0.65, 1.0),
		"knots": Vector2(0.3, 0.8)}
	_save("colliding_galaxies", "Colliding galaxies", [merger], [_bind(["Galaxy"], 7)], 1.0, PackedStringArray())

	_place_hand_made()
	quit()


## Sets the type's place in the list and its group from GROUPS.
func _place(def: PixelGenPlanetDef, file: String) -> void:
	var order := 0
	for group in GROUPS:
		for name in GROUPS[group]:
			if name == file:
				def.sort_order = order
				def.group = group
				return
			order += 1
	push_error("make_planet_defs: %s is not in GROUPS" % file)


## Writes order and group into the hand-made .tres files as text, so nothing
## else in them changes (re-saving them from a script would drop their uids).
func _place_hand_made() -> void:
	for file: String in HAND_MADE:
		var probe := PixelGenPlanetDef.new()
		_place(probe, file)
		var path: String = DEFS + file + ".tres"
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		var out := PackedStringArray()
		var in_resource := false
		for line in lines:
			if line.begins_with("sort_order = ") or line.begins_with("group = "):
				continue
			out.append(line)
			if line == "[resource]":
				in_resource = true
			elif in_resource and line.begins_with("display_name = "):
				out.append("group = &\"%s\"" % probe.group)
				if probe.sort_order != 0:
					out.append("sort_order = %d" % probe.sort_order)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("\n".join(out))
		f.close()
		print("%s: placed" % file)


func _copy(layer: PixelGenPlanetLayer) -> PixelGenPlanetLayer:
	return layer.duplicate(true)


## A layer for one of the new shaders: animated in whole turns, one per loop.
func _layer(layer_name: String, shader: String, values: Dictionary) -> PixelGenPlanetLayer:
	var layer := PixelGenPlanetLayer.new()
	layer.name = layer_name
	layer.material = ShaderMaterial.new()
	layer.material.shader = load(SHADERS + shader + ".gdshader")
	for key in values:
		layer.material.set_shader_parameter(key, values[key])
	# The rest keep the shader's own defaults (read from its source: headless
	# Godot doesn't compile shaders), so describe_params shows them.
	var re := RegEx.create_from_string("uniform\\s+(float|int|bool|vec2)\\s+(\\w+)[^=;]*=\\s*([^;]+);")
	for m in re.search_all(layer.material.shader.code):
		var key := m.get_string(2)
		if values.has(key):
			continue
		var text := m.get_string(3).strip_edges()
		match m.get_string(1):
			"float": layer.material.set_shader_parameter(key, float(text))
			"int": layer.material.set_shader_parameter(key, int(text))
			"bool": layer.material.set_shader_parameter(key, text == "true")
			"vec2":
				var xy := text.trim_prefix("vec2(").trim_suffix(")").split(",")
				layer.material.set_shader_parameter(key, Vector2(float(xy[0]), float(xy[1])))
	layer.uses_dither = true
	layer.live_time = PixelGenPlanetLayer.LiveTime.CONSTANT
	layer.live_time_scale = 0.002
	layer.loop_time = PixelGenPlanetLayer.LoopTime.TAU_TIMES_SPEED
	return layer


func _bind(layers: Array, count: int, uniform := &"colors") -> PixelGenColorBinding:
	var b := PixelGenColorBinding.new()
	b.layers = PackedStringArray(layers)
	b.count = count
	b.uniform = uniform
	return b


func _save(file: String, display_name: String, layers: Array, bindings: Array, canvas := 1.0,
		extras := PackedStringArray(["halo", "rings", "moons", "aurora", "shield"])) -> void:
	var def := PixelGenPlanetDef.new()
	def.id = StringName("planet." + file)
	def.display_name = display_name
	_place(def, file)
	def.layers.assign(layers)
	def.color_bindings.assign(bindings)
	def.canvas_scale = canvas
	def.gui_zoom = 1.0
	def.allowed_extras = extras
	def.palette_recipe = load(RECIPES + file + ".gd")
	if file in ["desert", "ocean", "toxic", "ash_world", "ice_giant", "jungle_world", "hot_jupiter", "swamp_world", "red_dwarf", "tundra", "reef_world", "savanna", "brown_dwarf", "autumn_world", "blue_giant", "alien_flora", "dust_world", "iron_world", "red_giant", "ruined_world", "pastel_giant"]:
		var cols: PackedColorArray = def.palette_recipe.new().generate(PixelGenSeedStream.new(DEFAULT_PALETTE_SEED))
		var start := 0
		for b in bindings:
			for layer_name in b.layers:
				def.get_layer(layer_name).material.set_shader_parameter(b.uniform, cols.slice(start, start + b.count))
			start += b.count
	var err := ResourceSaver.save(def, DEFS + file + ".tres")
	print("%s: %s" % [file, "saved" if err == OK else error_string(err)])
