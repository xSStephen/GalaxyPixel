shader_type canvas_item;
render_mode blend_mix;
// Wolf-Rayet star: a blazing hot star blowing itself apart. Clumpy shells of
// gas leave it and spread outward, fading as they go, while a fierce wind
// streams off its surface. A new shell takes the place of each one that fades,
// so the loop has no seam (time 0 -> 2*PI with time_speed 1).
// Drawn on a layer bigger than the star (planet_scale = layer / star).

uniform float pixels : hint_range(10, 900) = 250.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.5;
uniform float shells : hint_range(1.0, 5.0, 1.0) = 3.0;
uniform float clumps : hint_range(2.0, 12.0, 1.0) = 6.0;
uniform float wind : hint_range(0.0, 1.0) = 0.5;
uniform float squash : hint_range(0.6, 1.0) = 0.85;
// 0: core, 1: surface, 2: shells bright, 3: shells dim, 4: wind
uniform vec4 colors[5] : source_color;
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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	p.y /= squash;
	float r = length(p) * 2.0; // 1 = the star's edge
	float ang = atan(p.y, p.x);
	float max_r = planet_scale * 0.95;
	vec4 col = vec4(0.0);

	// Wind: streaks running straight out from the star (two noise tiles per loop).
	if (r > 1.0) {
		float streak = fbm(vec2(ang / TAU * 2.0 * round(size) * 4.0, r * size * 0.5 - t / PI * size));
		if (streak > 0.72 - wind * 0.15 && r < max_r * 0.8 && dith) {
			col = colors[4];
			col.a = 0.6;
		}
	}
	// Shells: each one leaves the star and fades out at the edge; they are
	// evenly spaced in time, so when one fades the next is in its place.
	float ns = floor(shells);
	for (int k = 0; k < 5; k++) {
		float fk = float(k);
		if (fk >= ns) {
			break;
		}
		float life = fract(fk / ns + t / TAU);
		float shell_r = 1.1 + life * (max_r - 1.1);
		// Whole noise tiles round the circle, so there is no seam on one side.
		float clump = noise(vec2(ang / TAU * 2.0 * round(size) * max(1.0, floor(clumps / 3.0)), fk * 7.0 + 1.5));
		// Ragged: the shell's width and edge vary with fine grain round it.
		float grain = fbm(vec2(ang / TAU * 2.0 * round(size) * 2.0, r * size * 2.0 + fk * 3.0));
		float thick = (0.08 + clump * 0.18) * (0.5 + grain);
		float edge = abs(r - shell_r) / max(thick * (1.0 - life * 0.5), 0.001);
		if (edge < 1.0 && clump + (grain - 0.5) * 0.5 > 0.3 + life * 0.35 && (edge < 0.6 || dith)) {
			col = life < 0.5 ? colors[2] : colors[3];
			if (life > 0.6 && !dith) {
				col = vec4(0.0);
			}
		}
	}
	// The star: white-hot middle, boiling surface.
	if (r < 1.0) {
		float boil = fbm(vec2(ang / TAU * 2.0 * round(size) + t / PI * size, r * size));
		col = r < 0.55 + boil * 0.3 ? colors[0] : colors[1];
	}
	COLOR = col;
}
