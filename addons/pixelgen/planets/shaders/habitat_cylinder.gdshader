shader_type canvas_item;
render_mode blend_mix;
// Habitat cylinder: a giant space habitat, a cylinder spinning about its
// length. Strips of land and long windows alternate round it; the end caps
// carry a docking hub with a blinking light. It spins once per loop (time
// 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 600) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.5;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float length_ : hint_range(0.5, 0.9) = 0.78;
uniform float radius : hint_range(0.1, 0.25) = 0.17;
uniform float strips : hint_range(2.0, 4.0, 1.0) = 3.0;
uniform float end_tilt : hint_range(0.2, 0.6) = 0.35;
// 0-1: land (lit, dark), 2-3: windows (glint, dark), 4-5: hull (light, dark), 6: lights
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

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	// Into the cylinder's frame: its length along x.
	vec2 q = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec2 light_q = vec2(light.x * c + light.y * s, -light.x * s + light.y * c);
	float half_len = length_ * 0.5;
	vec4 col = vec4(0.0);

	// End caps: ellipses (the ends seen at a slant); the far one first.
	vec2 cap_far = (q - vec2(-half_len, 0.0)) / vec2(radius * end_tilt, radius);
	vec2 cap_near = (q - vec2(half_len, 0.0)) / vec2(radius * end_tilt, radius);
	if (dot(cap_far, cap_far) < 1.0) {
		col = colors[5];
	}
	// The body: for a pixel at height y across the cylinder, the surface angle is asin(y / r).
	if (abs(q.x) < half_len && abs(q.y) < radius) {
		float across = q.y / radius;
		float phi = asin(clamp(across, -1.0, 1.0)); // angle round the cylinder, facing us = 0
		float around = phi + t; // it spins
		float ns = floor(strips);
		float strip = fract(around / TAU * ns * 2.0);
		bool window = strip < 0.5;
		float lit = cos(phi) * 0.5 + dot(vec2(0.0, sin(phi)), light_q) * 0.8;
		if (window) {
			col = lit > 0.45 ? colors[2] : colors[3];
		} else {
			float fields = fbm(vec2(q.x * size * 4.0, around / TAU * 2.0 * round(size)));
			col = (fields + lit * 0.4 > 0.6) ? colors[0] : colors[1];
		}
		// Hull ribs every so often along the length.
		if (fract((q.x / length_ + 0.5) * 8.0) < 0.06) {
			col = colors[5];
		}
		// Rims along the top and bottom edge.
		if (abs(across) > 0.9) {
			col = colors[4];
		}
	}
	// The near end cap: hull with a docking hub and its light.
	if (dot(cap_near, cap_near) < 1.0) {
		col = dot(cap_near, cap_near) < 0.25 ? colors[4] : colors[5];
		if (dot(cap_near, cap_near) < 0.05 && sin(t * 3.0) > 0.0) {
			col = colors[6];
		}
	}
	COLOR = col;
}
