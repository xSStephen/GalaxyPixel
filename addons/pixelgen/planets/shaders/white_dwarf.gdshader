shader_type canvas_item;
render_mode blend_mix;
// White dwarf: a tiny, intensely bright star inside the hourglass nebula it
// shed: two glowing lobes with bright outlines, a ring round the waist and a
// faint outer halo. The star twinkles and the gas shimmers through one loop
// (time 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.4;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float lobe_size : hint_range(0.15, 0.3) = 0.22;
uniform float waist : hint_range(0.0, 0.5) = 0.25;
uniform float ring : hint_range(0.0, 1.0) = 0.6;
uniform float core : hint_range(0.01, 0.05) = 0.025;
// 0: star, 1: glow, 2: lobe edges, 3: lobe gas, 4: waist ring, 5: outer halo
uniform vec4 colors[6] : source_color;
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
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 sway = vec2(cos(t), sin(t)) * 0.06;
	float gas = fbm(p * size * 2.0 + sway * size);
	vec4 col = vec4(0.0);

	// Outer halo: a faint, ragged ball of old gas.
	float r = length(p);
	if (r < 0.46 && fbm(p * size + 7.0 - sway * size) * (1.0 - r * 1.6) > 0.25 && dith) {
		col = colors[5];
	}
	// Lobes: two bubbles above and below the star, outlined where they are thickest.
	for (int k = 0; k < 2; k++) {
		float sgn = k == 0 ? 1.0 : -1.0;
		vec2 lc = vec2(0.0, sgn * lobe_size * 0.9);
		vec2 lq = (p - lc) / vec2(lobe_size * (0.75 + waist * 0.4), lobe_size);
		float lr = length(lq) + (gas - 0.5) * 0.35;
		if (lr < 1.0) {
			col = lr > 0.82 ? colors[2] : ((gas > 0.5 || (gas > 0.4 && dith)) ? colors[3] : col);
		}
	}
	// The waist ring, seen tilted: a bright ellipse round the star.
	vec2 wq = vec2(p.x / (lobe_size * 0.75), p.y / (lobe_size * 0.25));
	float wr = length(wq);
	if (ring > 0.0 && abs(wr - 1.0) < 0.18 * ring && (wq.y > 0.0 || abs(p.x) > lobe_size * 0.2)) {
		col = colors[4];
	}
	// The star: tiny and blazing, twinkling twice per loop.
	float twinkle = 0.5 + 0.5 * sin(t * 2.0);
	float glow_r = core * (2.4 + twinkle * 1.2);
	if (r < glow_r && (r < glow_r * 0.6 || dith)) {
		col = colors[1];
	}
	// Spikes of light.
	if ((abs(p.x) < 0.004 && abs(p.y) < glow_r * 2.0) || (abs(p.y) < 0.004 && abs(p.x) < glow_r * 2.0)) {
		col = colors[1];
	}
	if (r < core) {
		col = colors[0];
	}
	COLOR = col;
}
