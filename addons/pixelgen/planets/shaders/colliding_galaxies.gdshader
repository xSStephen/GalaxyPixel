shader_type canvas_item;
render_mode blend_mix;
// Colliding galaxies: two bright cores pulling each other apart. Each throws
// out a long curved tidal tail, a short bridge reaches toward the other, and
// pink starburst knots light up where they meet. Stars stream along the tails
// and the knots flicker through one loop (time 0 -> 2*PI with time_speed 1).
// Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float separation : hint_range(0.05, 0.2) = 0.12;
uniform float curl : hint_range(1.0, 8.0) = 4.5;
uniform float tail_length : hint_range(0.2, 0.5) = 0.38;
uniform float tail_width : hint_range(0.1, 0.5) = 0.28;
uniform float imbalance : hint_range(0.6, 1.0) = 0.8;
uniform float knots : hint_range(0.0, 1.0) = 0.5;
uniform float drift : hint_range(0.0, 0.2) = 0.06;
// 0: cores, 1-3: stars bright -> dim, 4: faint glow, 5: starburst knots, 6: field stars
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float rand(vec2 coord) {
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

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(41.31, 289.73)) + seed * 7.13) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

// One spiral arm around the origin of q: starts at angle a0, curls outward,
// fades out at len and widens as it goes.
float arm(vec2 q, float a0, float len) {
	float r = length(q);
	float d = mod(atan(q.y, q.x) - a0 - curl * r + PI, TAU) - PI;
	float w = tail_width * (0.2 + r);
	return max(0.0, 1.0 - abs(d) * r / (w * 0.35)) * (1.0 - smoothstep(len * 0.5, len, r));
}

// A galaxy: its core glow plus a long tail and a short bridge.
float galaxy(vec2 q, float a0, float scale) {
	float r = length(q) / scale;
	float core = max(0.0, 1.0 - r / 0.08);
	float disc = max(0.0, 1.0 - r / 0.2) * 0.6;
	float tail = arm(q / scale, a0, tail_length);
	float bridge = arm(q / scale, a0 + PI, tail_length * 0.45) * 0.8;
	return max(core * 1.6, max(disc, max(tail, bridge)));
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	p.y *= 1.3;
	p *= 0.62;

	// The two galaxies face each other, turned half a turn apart; one is smaller.
	vec2 ca = vec2(-separation, 0.03);
	vec2 cb = vec2(separation, -0.03) * imbalance;
	float ga = galaxy(p - ca, PI * 0.5, 1.0);
	float gb = galaxy(p - cb, PI * 1.5, imbalance);
	float g = max(ga, gb) + min(ga, gb) * 0.5;
	g *= 1.0 - smoothstep(0.42, 0.5, length(uv - 0.5));

	// Stars stream along the tails: the noise sways on a circle, so it comes back.
	vec2 sway = vec2(cos(t), sin(t)) * drift;
	float n = fbm(p * size * 2.0 + sway * size);
	float v = g * (0.55 + n * 0.9);
	vec4 col = vec4(0.0);
	if (v > 1.25) {
		col = colors[0];
	} else if (v > 0.85) {
		col = colors[1];
	} else if (v > 0.55) {
		col = colors[2];
	} else if (v > 0.32 || (v > 0.24 && dith)) {
		col = colors[3];
	} else if (v > 0.14 && dith && n > 0.45) {
		col = colors[4];
	}

	// Starburst knots, thickest where the two overlap.
	vec2 cell = floor(uv * pixels / 2.0);
	float h = hash(cell);
	float meet = min(ga, gb) * 2.0 + g * 0.3;
	if (h < knots * meet * 0.25 && v > 0.4 && v < 1.25 && sin(t + h * 80.0) > -0.4) {
		col = colors[5];
	}
	// A few field stars, twinkling.
	vec2 sc = floor(uv * pixels / 6.0);
	float sh = hash(sc + 17.0);
	if (sh < 0.06 && mod(floor(uv * pixels), 6.0) == vec2(3.0) && sin(t + sh * 90.0) > -0.2 && col.a == 0.0) {
		col = colors[6];
	}
	COLOR = col;
}
