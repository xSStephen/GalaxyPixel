shader_type canvas_item;
render_mode blend_mix;
// Mining world: a planet being stripped for ore. Huge terraced pits, exposed
// ore veins, roads between them, and the smelters' lights on the night side.
// It turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float pits : hint_range(0.0, 1.0) = 0.5;
uniform float terraces : hint_range(2.0, 8.0, 1.0) = 5.0;
uniform float ore : hint_range(0.0, 0.08) = 0.03;
uniform float lights : hint_range(0.0, 1.0) = 0.6;
// 0-2: rock lit -> dark, 3: terrace edges, 4: machinery, 5: lights, 6: ore
uniform vec4 colors[7] : source_color;
uniform float size = 4.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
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
		float rock = fbm(g);
		float shade = d + (rock - 0.5) * 0.25;
		col = shade < light_border_1 ? colors[0] : (shade < light_border_2 ? colors[1] : colors[2]);
		bool night = shade > light_border_2;

		// Pits: one cell in a few holds a terraced crater, stepped like a staircase.
		float per_tile = 2.0;
		vec2 pg = g * per_tile;
		vec2 cell = floor(pg);
		vec2 f = fract(pg) - 0.5;
		float has_pit = cell_hash(cell, per_tile, 1.0);
		float pr = length(f * vec2(1.0, 1.3)) / 0.48;
		bool in_pit = has_pit < pits && pr < 1.0;
		if (in_pit) {
			float step_n = floor(pr * floor(terraces));
			float edge = fract(pr * floor(terraces));
			col = step_n < 1.0 ? colors[2] : (edge < 0.25 ? colors[3] : (mod(step_n, 2.0) < 1.0 ? colors[1] : colors[2]));
			if (step_n < 1.0 && cell_hash(cell, per_tile, 5.0) < 0.5) {
				col = colors[6]; // ore at the bottom
			}
		}
		// Roads: straight cuts between the pits.
		bool road = (abs(f.x) < 0.04 || abs(f.y) < 0.04) && !in_pit;
		if (road) {
			col = night ? colors[2] : colors[3];
		}
		// Ore veins in the rock.
		if (!in_pit && abs(fbm(g * 2.0 + 9.0) - 0.5) < ore) {
			col = colors[6];
		}
		// Machinery on the pit rims, and the lights of the night shift.
		if (in_pit && pr > 0.9 && cell_hash(cell, per_tile, 7.0) < 0.6 && abs(f.x) < 0.1) {
			col = colors[4];
		}
		if (night) {
			float blink = sin(t * 2.0 + cell_hash(cell, per_tile, 9.0) * TAU);
			if ((road && fract(pg.x * 3.0 + pg.y * 3.0) < 0.3 && cell_hash(cell, per_tile, 11.0) < lights) ||
				(in_pit && pr > 0.85 && pr < 1.0 && blink > 0.0 && cell_hash(cell, per_tile, 13.0) < lights)) {
				col = colors[5];
			}
		}
	}
	COLOR = col;
}
