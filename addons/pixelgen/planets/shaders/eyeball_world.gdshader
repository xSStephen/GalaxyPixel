shader_type canvas_item;
render_mode blend_mix;
// Eyeball world: a tidally locked planet. The side facing the light is
// scorched, the night side is ice, and between them is a living ring of land,
// water and drifting clouds. Loops when time goes 0 -> 2*PI with time_speed 1.

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float hot_radius : hint_range(0.05, 0.5) = 0.24;
uniform float life_width : hint_range(0.05, 0.4) = 0.2;
uniform float land_cutoff : hint_range(0.0, 1.0) = 0.52;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.6;
uniform float wobble : hint_range(0.0, 0.3) = 0.12;
// 0-1: scorched (light, dark), 2-3: land (light, dark), 4: water, 5-6: ice (lit, shadow), 7: clouds
uniform vec4 colors[8] : source_color;
uniform float size = 6.0;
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

vec2 spherify(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	float z = sqrt(1.0 - dot(centered, centered));
	return centered / (z + 1.0) * 0.5 + 0.5;
}

vec2 rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float a = step(length(uv - vec2(0.5)), 0.49999);
	float d = distance(uv, light_origin);
	vec2 s = rotate(spherify(uv), rotation);
	float t = time * time_speed;

	// Zone edges wander with the terrain.
	float terrain = fbm(s * size);
	float zd = d + (terrain - 0.5) * wobble * 2.0;
	float edge = (1.0 / pixels) * dither_size;
	vec4 col;
	if (zd < hot_radius || (zd < hot_radius + edge && dith)) {
		col = fbm(s * size * 2.0 + 3.0) > 0.5 ? colors[0] : colors[1];
	} else if (zd < hot_radius + life_width || (zd < hot_radius + life_width + edge && dith)) {
		float land = fbm(s * size * 1.4 + 7.0);
		if (land > land_cutoff) {
			col = land > land_cutoff + 0.08 ? colors[3] : colors[2];
		} else {
			col = colors[4];
		}
		// Clouds drift round the living ring: two noise tiles per loop.
		float cloud = fbm(vec2(s.x * size * 0.5 + t / 3.14159 * size, s.y * size));
		if (cloud > cloud_cover) {
			col = colors[7];
		}
	} else {
		col = d > 0.62 ? colors[6] : colors[5];
		if (d > 0.56 && d < 0.62 && dith) {
			col = colors[6];
		}
	}
	COLOR = vec4(col.rgb, a * col.a);
}
