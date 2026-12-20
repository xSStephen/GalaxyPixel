shader_type canvas_item;
render_mode blend_mix;
// Iceberg sea: a cold ocean world with ice caps at the poles and icebergs
// drifting across the open sea. The planet turns once per loop and the bergs
// drift once more on top of that (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.45;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float caps : hint_range(0.3, 0.9) = 0.6;
uniform float bergs : hint_range(0.0, 0.6) = 0.25;
uniform float berg_cells : hint_range(3.0, 10.0, 1.0) = 6.0;
// 0-1: sea (lit, deep), 2-3: ice (bright, shadow), 4: cap edge, 5: cloud
uniform vec4 colors[6] : source_color;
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
		bool dark = d > light_border_1 + (fbm(g * 2.0) - 0.5) * 0.05;
		col = dark ? colors[1] : colors[0];
		if (!dark && d > light_border_1 - (1.0 / pixels) * dither_size * 2.0 && dith) {
			col = colors[1];
		}
		// Polar caps with ragged edges.
		float cap_edge = caps + (fbm(g * 2.0 + 3.0) - 0.5) * 0.25;
		float pole = abs(m.y);
		if (pole > cap_edge) {
			col = dark ? colors[3] : colors[2];
		} else if (pole > cap_edge - 0.04) {
			col = colors[4];
		} else {
			// Icebergs: cells of a drifting grid, a few of them ice. The grid drifts
			// one more turn per loop on top of the planet's own turn.
			float per_tile = floor(berg_cells);
			vec2 bg = vec2(g.x + t / PI * size, g.y) * per_tile;
			vec2 cell = floor(bg);
			vec2 f = fract(bg) - 0.5;
			float h = cell_hash(cell, per_tile, 1.0);
			float shape = max(abs(f.x + f.y * 0.4), abs(f.y - f.x * 0.3));
			float rad = 0.16 + cell_hash(cell, per_tile, 2.0) * 0.22;
			if (h < bergs && shape < rad) {
				col = (dark || f.x + f.y > rad * 0.6) ? colors[3] : colors[2];
			}
		}
		// Thin cloud.
		float cloud = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 7.0));
		if (cloud > 0.72 && !dark) {
			col = colors[5];
		}
		if (d > light_border_2 && dith) {
			col = col * vec4(0.7, 0.72, 0.85, 1.0);
		}
	}
	COLOR = col;
}
