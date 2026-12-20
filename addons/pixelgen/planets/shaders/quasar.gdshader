shader_type canvas_item;
render_mode blend_mix;
// Quasar: a blazing core inside a swirling disk, with two narrow jets shooting
// out both ways. Bright knots travel up the jets and the disk swirls, once per
// loop (time 0 -> 2*PI with time_speed 1). Drawn on a layer bigger than the
// disk (planet_scale = layer / body; the disk's radius is 0.5).

uniform float pixels : hint_range(10, 900) = 250.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.5;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.5;
uniform float flatten : hint_range(0.1, 0.6) = 0.28;
uniform float core : hint_range(0.04, 0.2) = 0.09;
uniform float jet_length : hint_range(0.5, 1.25) = 1.1;
uniform float jet_width : hint_range(0.01, 0.08) = 0.035;
uniform float knots : hint_range(2.0, 8.0, 1.0) = 4.0;
// 0: core, 1: core glow, 2-4: disk bright -> dark, 5-6: jets (bright, dim)
uniform vec4 colors[7] : source_color;
uniform float size = 6.0;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

vec4 disk_at(vec2 q, float t, bool dith) {
	float r = length(q);
	if (r < core * 1.5 || r > 0.5) {
		return vec4(0.0);
	}
	float ang = atan(q.y, q.x);
	float k = (r - core * 1.5) / (0.5 - core * 1.5);
	float swirl = fbm(vec2((ang - t * 2.0) / TAU * 2.0 * round(size), r * size * 3.0));
	float v = (1.0 - k) * 0.85 + swirl * 0.45;
	if (v > 0.9) {
		return colors[2];
	} else if (v > 0.65) {
		return colors[3];
	} else if (v > 0.42 || (v > 0.3 && dith)) {
		return colors[4];
	}
	return vec4(0.0);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 q = vec2(p.x, p.y / flatten);
	vec4 col = vec4(0.0);

	// Far half of the disk.
	if (q.y < 0.0) {
		col = disk_at(q, t, dith);
	}
	// Jets: straight up and down the disk's axis, widening a little, with knots
	// running outward (each knot reaches the end once per loop).
	float along = abs(p.y);
	if (along > core && along < jet_length) {
		float k = along / jet_length;
		float w = jet_width * (0.6 + k * 0.8);
		float wobble = sin(along * 9.0 + (p.y > 0.0 ? 1.0 : 2.0)) * jet_width * 0.4;
		float off = abs(p.x - wobble);
		if (off < w) {
			col = (off < w * 0.45 && k < 0.8) ? colors[5] : colors[6];
			if (k > 0.85 && !dith) {
				col = vec4(0.0);
			}
			float nk = floor(knots);
			float knot = fract(k * nk - t / TAU * nk);
			if (knot < 0.18 && off < w * 0.9) {
				col = colors[5];
			}
		}
	}
	// Core and its glow.
	float r = length(vec2(p.x, p.y / max(flatten, 0.6)));
	if (r < core * 2.2 && (r < core * 1.5 || dith)) {
		col = colors[1];
	}
	if (r < core) {
		col = colors[0];
	}
	// Near half of the disk, in front of the core.
	if (q.y >= 0.0) {
		vec4 front = disk_at(q, t, dith);
		if (front.a > 0.0) {
			col = front;
		}
	}
	COLOR = col;
}
