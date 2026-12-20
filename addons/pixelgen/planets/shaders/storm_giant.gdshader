shader_type canvas_item;
render_mode blend_mix;
// Storm giant: gas bands with one big rotating storm eye and lightning on the
// night side. Loops seamlessly when time goes 0 -> 2*PI with time_speed 1.

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float light_border_1 : hint_range(0.0, 1.0) = 0.42;
uniform float light_border_2 : hint_range(0.0, 1.0) = 0.62;
uniform float bands : hint_range(2.0, 30.0) = 11.0;
uniform float turbulence : hint_range(0.0, 3.0) = 1.2;
uniform float eye_x : hint_range(0.2, 0.8) = 0.42;
uniform float eye_y : hint_range(0.2, 0.8) = 0.62;
uniform float eye_size : hint_range(0.05, 0.4) = 0.2;
uniform float eye_swirl : hint_range(0.0, 12.0) = 6.0;
uniform float lightning : hint_range(0.0, 1.0) = 0.5;
// 0-4: bands light -> dark, 5: storm eye, 6: lightning
uniform vec4 colors[7] : source_color;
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

// Band value at a point; x scrolls by exactly one noise tile per loop.
float band_value(vec2 p, float t) {
	vec2 q = vec2(p.x + t / 6.28318 * 2.0, p.y);
	float n = fbm(q * size);
	return 0.5 + 0.5 * sin(p.y * bands + n * turbulence * 6.0);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV);
	float a = step(length(uv - vec2(0.5)), 0.49999);
	float d_light = distance(uv, light_origin);
	vec2 s = rotate(spherify(uv), rotation);
	float t = time * time_speed;

	// Storm eye: a fixed swirl, plus rings that spin a whole number of turns per
	// loop (inner rings faster), so the last frame meets the first.
	vec2 eye_position = vec2(eye_x, eye_y);
	vec2 to_eye = s - eye_position;
	float r = length(to_eye) / eye_size;
	float inside = 1.0 - smoothstep(0.0, 1.0, r);
	float ring_speed = r < 1.0 ? floor((1.0 - r) * 3.0) + 1.0 : 0.0;
	float twist = inside * eye_swirl + ring_speed * t;
	vec2 p = eye_position + rotate(to_eye + 0.5, twist) - 0.5;
	float v = band_value(p, t);
	if (r < 1.0) {
		v = mix(v, 0.5 + 0.5 * sin(r * 14.0 - t * 2.0), 0.45 * (1.0 - r));
	}

	// Light: brighter values on the lit side, darker beyond the borders.
	float shade = v * 0.8 + d_light * 1.0 - 0.1;
	float border = (1.0 / pixels) * dither_size;
	if (d_light > light_border_1 && d_light < light_border_1 + border && (dith || !should_dither)) {
		shade += 0.12;
	}
	if (d_light > light_border_2) {
		shade += 0.25;
	}
	int idx = int(clamp(floor(shade * 4.0), 0.0, 4.0));
	vec4 col = colors[idx];
	if (r < 0.22) {
		col = colors[5];
	}

	// Lightning: a few cells on the dark side flash twice per loop.
	vec2 cell = floor(s * 9.0);
	float pick = rand(cell + vec2(3.0, 7.0));
	float pulse = pow(max(0.0, sin(t * 2.0 + pick * 6.28318)), 24.0);
	if (d_light > light_border_1 && pick > 1.0 - lightning * 0.25 && pulse > 0.4) {
		vec2 f = fract(s * 9.0) - 0.5;
		if (abs(f.x + f.y * 0.4) < 0.08 && abs(f.y) < 0.4) {
			col = colors[6];
		}
	}
	COLOR = vec4(col.rgb, a * col.a);
}
