shader_type canvas_item;
render_mode blend_mix;
// Shattered planet: a world split into pieces that drift apart around a glowing
// core, with hot crack faces and a ring of debris. Drawn on a layer bigger than
// the planet (planet_scale = layer size / planet size). Loops seamlessly when
// time goes 0 -> 2*PI with time_speed 1.

uniform float pixels : hint_range(10, 450) = 150.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.5;
uniform float pieces : hint_range(3.0, 9.0, 1.0) = 7.0;
uniform float spread : hint_range(0.0, 0.2) = 0.07;
uniform float crack_glow : hint_range(0.0, 0.2) = 0.06;
uniform float debris : hint_range(0.0, 12.0, 1.0) = 9.0;
// 0-2: rock light -> dark, 3-4: hot cracks (bright, deep), 5-6: core (bright, outer)
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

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

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

// Centre of piece k inside the unit disc (planet space, centre 0.5).
vec2 piece_centre(float k, float n) {
	float ang = (k + hash(k) * 0.6) / n * 6.28318 + rotation;
	float rad = 0.2 + hash(k + 5.0) * 0.17;
	return vec2(0.5) + vec2(cos(ang), sin(ang)) * rad;
}

// Nearest and second-nearest piece centre for a point (planet space).
vec3 nearest_piece(vec2 p, float n) {
	float best = 9.0;
	float second = 9.0;
	float best_k = 0.0;
	for (int k = 0; k < 9; k++) {
		if (float(k) >= n) {
			break;
		}
		float d = distance(p, piece_centre(float(k), n));
		if (d < best) {
			second = best;
			best = d;
			best_k = float(k);
		} else if (d < second) {
			second = d;
		}
	}
	return vec3(best_k, best, second);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV);
	// Planet space: the planet's own disc is the unit square in the middle.
	vec2 p = (uv - 0.5) * planet_scale + 0.5;
	float d_light = distance(p, light_origin);
	float t = time * time_speed;
	vec4 col = vec4(0.0);

	// Core, seen through the gaps.
	float core_d = distance(p, vec2(0.5));
	float core_r = 0.16 + 0.015 * sin(t * 2.0);
	if (core_d < core_r) {
		col = core_d < core_r * 0.6 ? colors[5] : colors[6];
	} else if (core_d < core_r + 0.05 && (dith || !should_dither)) {
		col = vec4(colors[6].rgb, 0.6);
	}

	// Pieces: each is its own region of the disc, pushed outward and breathing.
	float n = floor(pieces);
	for (int k = 0; k < 9; k++) {
		if (float(k) >= n) {
			break;
		}
		vec2 c = piece_centre(float(k), n);
		vec2 out_dir = normalize(c - vec2(0.5) + vec2(0.0001));
		float push = spread * (1.0 + 0.35 * sin(t + hash(float(k) + 2.0) * 6.28318));
		vec2 q = p - out_dir * push;
		if (distance(q, vec2(0.5)) > 0.49) {
			continue;
		}
		// Jagged cracks: look the piece up at a point nudged by noise.
		vec2 jag = vec2(fbm(q * 9.0 + 1.7), fbm(q * 9.0 + 8.3)) - 0.5;
		vec3 np = nearest_piece(q + jag * 0.09, n);
		if (int(np.x) != k) {
			continue;
		}
		// Surface: rocky noise and light; cracks glow along the piece edges.
		float rock = fbm(q * size + float(k) * 3.1);
		float shade = rock * 0.6 + d_light * 1.2;
		if (should_dither && dith && fract(shade * 3.0) > 0.7) {
			shade += 0.15;
		}
		int idx = int(clamp(floor(shade * 2.2), 0.0, 2.0));
		col = colors[idx];
		float edge = np.z - np.y;
		if (edge < crack_glow) {
			col = edge < crack_glow * 0.45 ? colors[3] : colors[4];
		}
		break;
	}

	// Debris: small rocks circling the planet once per loop.
	for (int j = 0; j < 12; j++) {
		if (float(j) >= floor(debris)) {
			break;
		}
		float fj = float(j);
		float orbit = 0.56 + hash(fj + 40.0) * 0.18;
		float ang = hash(fj + 50.0) * 6.28318 + t * (hash(fj + 60.0) > 0.5 ? 1.0 : -1.0);
		vec2 rock_pos = vec2(0.5) + vec2(cos(ang), sin(ang) * 0.45) * orbit;
		float rock_r = 0.018 + hash(fj + 70.0) * 0.026;
		if (distance(p, rock_pos) < rock_r && col.a < 0.5) {
			col = distance(rock_pos, light_origin) < 0.6 ? colors[1] : colors[2];
		}
	}
	COLOR = col;
}
