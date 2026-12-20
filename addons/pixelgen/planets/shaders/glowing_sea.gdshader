shader_type canvas_item;
render_mode blend_mix;
// Glowing sea: an ocean world with a few islands. By day the sea is blue; on
// the night side it is lit by swirls of glowing plankton that pulse and drift.
// It turns once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.42;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.58;
uniform float islands : hint_range(0.5, 0.8) = 0.66;
uniform float glow : hint_range(0.0, 1.0) = 0.6;
uniform float swirl : hint_range(0.0, 3.0) = 1.5;
// 0-1: sea (lit, deep), 2-3: islands (lit, dark), 4: cloud, 5-6: glow (bright, dim)
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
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
		float night = smoothstep(light_border_1 - 0.12, light_border_2, d);
		bool dark = d > light_border_1 + (fbm(g * 2.0) - 0.5) * 0.05;
		float land = fbm(g);
		if (land > islands) {
			col = dark ? colors[3] : colors[2];
		} else {
			col = dark ? colors[1] : colors[0];
			if (!dark && d > light_border_1 - (1.0 / pixels) * dither_size * 2.0 && dith) {
				col = colors[1];
			}
			// Plankton: swirling streaks in the water, glowing only in the dark.
			// The swirl moves on a circle, so it comes back each loop.
			vec2 sway = vec2(cos(t), sin(t)) * 0.4;
			vec2 q = vec2(fbm(g * 2.0 + sway), fbm(g * 2.0 + vec2(3.1, 1.7) - sway));
			float streak = fbm(g * 2.0 + q * swirl * 2.0);
			float pulse = 0.85 + 0.15 * sin(t * 2.0 + streak * 6.0);
			float v = streak * pulse * night * glow * 1.6;
			if (v > 0.62) {
				col = colors[5];
			} else if (v > 0.45 || (v > 0.35 && dith)) {
				col = colors[6];
			}
		}
		// Scattered cloud.
		float cloud = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 5.0));
		if (cloud > 0.7 && night < 0.6) {
			col = colors[4];
		}
	}
	COLOR = col;
}
