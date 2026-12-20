shader_type canvas_item;
render_mode blend_mix;
// Supernova remnant: the glowing shell left by an exploded star. A ring of
// tangled filaments, a faint blue shock front outside it, a soft glow inside,
// and the dead star's core pulsing in the middle. The filaments drift and
// shimmer through one loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float radius : hint_range(0.2, 0.45) = 0.34;
uniform float thickness : hint_range(0.03, 0.2) = 0.09;
uniform float tangle : hint_range(0.0, 2.0) = 1.0;
uniform float squash : hint_range(0.6, 1.0) = 0.9;
uniform float drift : hint_range(0.0, 0.2) = 0.08;
// 0-1: filaments (bright, mid), 2: shock front, 3: inner glow, 4: core
uniform vec4 colors[5] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 5;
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
	p.y /= squash;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Noise round the ring, wrapped to whole tiles; it sways on a circle so it comes back.
	vec2 sway = vec2(cos(t), sin(t)) * drift;
	vec2 g = vec2(ang / TAU * 2.0 * round(size), r * size * 4.0) + sway * size;
	float bend = (fbm(g) - 0.5) * tangle * thickness * 2.0;
	float shell = abs(r - radius - bend) / thickness; // 0 in the middle of the shell
	float strands = fbm(g * 2.0 + vec2(0.0, 3.0));
	vec4 col = vec4(0.0);
	// Inner glow: faint, dithered.
	if (r < radius - thickness * 0.5 && fbm(g + 5.0) > 0.5 && dith) {
		col = colors[3];
		col.a = 0.7;
	}
	// Shock front: a thin, faint blue edge just outside.
	float shock = abs(r - radius - thickness * 1.3 - bend * 0.5);
	if (shock < thickness * 0.18 && dith) {
		col = colors[2];
	}
	// Filaments.
	if (shell < 1.0) {
		float v = (1.0 - shell) * 0.7 + strands * 0.6 - 0.25;
		float shimmer = 0.5 + 0.5 * sin(t + strands * 9.0);
		if (v > 0.55 + 0.1 * shimmer) {
			col = colors[0];
		} else if (v > 0.38 || (v > 0.28 && dith)) {
			col = colors[1];
		}
	}
	// The core: a dead star that pulses twice per loop.
	float pulse = 0.5 + 0.5 * sin(t * 2.0);
	if (r < 0.02 + 0.012 * pulse) {
		col = colors[4];
	} else if (r < 0.045 && dith && pulse > 0.5) {
		col = colors[3];
	}
	COLOR = col;
}
