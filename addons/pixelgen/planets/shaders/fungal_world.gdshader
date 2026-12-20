shader_type canvas_item;
render_mode blend_mix;
// Fungal world: a planet carpeted in giant mushroom caps, with drifting spore
// haze. By day the caps are coloured and lit; on the night side they glow,
// each pulsing on its own beat. It turns once per loop (time 0 -> 2*PI with
// time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float caps : hint_range(2.0, 8.0, 1.0) = 4.0;
uniform float cap_size : hint_range(0.2, 0.5) = 0.38;
uniform float spores : hint_range(0.0, 1.0) = 0.4;
// 0-1: ground (lit, dark), 2-3: caps (two kinds), 4: cap highlight, 5: night glow, 6: spores
uniform vec4 colors[7] : source_color;
uniform float size = 4.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float rand(vec2 coord) {
	coord = mod(coord, vec2(2.0, 1.0) * round(size));
	return fract(sin(dot(coord, vec2(12.9898, 78.233))) * 15.5453 * seed);
}

float noise(vec2 coord) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);
	float a = rand(i);
	float b = rand(i + vec2(1.0, 0.0));
	float c = rand(i + vec2(0.0, 1.0));
	float d = rand(i + vec2(1.0, 1.0));
	vec2 cubic = f * f * (3.0 - 2.0 * f);
	return mix(a, b, cubic.x) + (c - a) * cubic.y * (1.0 - cubic.x) + (d - b) * cubic.x * cubic.y;
}

float fbm(vec2 coord) {
	float value = 0.0;
	float scale = 0.5;
	for (int i = 0; i < OCTAVES; i++) {
		value += noise(coord) * scale;
		coord *= 2.0;
		scale *= 0.5;
	}
	return value;
}

// Hash of a whole cell number, wrapped to one turn of the planet (exact in floats).
float cell_hash(vec2 cell, float per_tile, float salt) {
	cell.x = mod(cell.x, 2.0 * round(size) * per_tile);
	return fract(sin(dot(cell, vec2(12.9898, 78.233)) + salt + seed) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = uv * 2.0 - 1.0;
	float r2 = dot(p, p);
	vec4 col = vec4(0.0);
	if (r2 < 1.0) {
		float t = time * time_speed;
		float c = cos(rotation);
		float s = sin(rotation);
		vec3 n = vec3(p, sqrt(1.0 - r2));
		vec3 m = vec3(n.x * c - n.y * s, n.x * s + n.y * c, n.z);
		float lon = atan(m.x, m.z) + t;
		float lat = asin(clamp(m.y, -1.0, 1.0));
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float d = distance(uv, light_origin);
		bool night = d > light_border_2;
		col = (d < light_border_1 || (d < light_border_1 + (1.0 / pixels) * dither_size * 2.0 && dith)) ? colors[0] : colors[1];

		// Caps: one per cell, jittered, of two kinds; the nearest cap centre wins.
		float per_tile = floor(caps);
		vec2 cg = g * per_tile;
		vec2 base = floor(cg);
		float best = 9.0;
		vec2 best_cell = base;
		vec2 best_off = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 cell = base + vec2(float(x), float(y));
				vec2 centre = cell + 0.5 + (vec2(cell_hash(cell, per_tile, 1.0), cell_hash(cell, per_tile, 2.0)) - 0.5) * 0.6;
				float rad = cap_size * (0.6 + cell_hash(cell, per_tile, 3.0) * 0.8);
				float dist = distance(cg, centre) / rad;
				if (dist < best) {
					best = dist;
					best_cell = cell;
					best_off = (cg - centre) / rad;
				}
			}
		}
		if (best < 1.0) {
			float kind = cell_hash(best_cell, per_tile, 4.0);
			if (night) {
				float beat = 0.5 + 0.5 * sin(t * 2.0 + kind * TAU);
				col = (best < 0.5 + 0.35 * beat) ? colors[5] : colors[1];
			} else {
				col = kind > 0.5 ? colors[2] : colors[3];
				// The rim of the cap is darker; a highlight towards the light.
				if (best > 0.82) {
					col = colors[1];
				}
				vec2 lightdir = normalize(light_origin - vec2(0.5) + vec2(0.0001));
				if (distance(best_off, vec2(lightdir.x, lightdir.y) * 0.4) < 0.28) {
					col = colors[4];
				}
				if (d > light_border_1 && dith && best > 0.4) {
					col = colors[1];
				}
			}
		}
		// Spore haze drifting over everything, two noise tiles per loop.
		float haze = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0));
		if (haze > 0.72 - spores * 0.2 && dith) {
			col = colors[6];
		}
	}
	COLOR = col;
}
