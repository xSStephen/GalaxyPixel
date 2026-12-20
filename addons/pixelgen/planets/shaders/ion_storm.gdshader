shader_type canvas_item;
render_mode blend_mix;
// Ion storm: a churning plasma cloud with lightning forking through it. Each
// bolt flashes on its own beat and lights up the cloud around it. Everything
// repeats once per loop (time 0 -> 2*PI with time_speed 1). Fills its frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float density : hint_range(0.0, 1.0) = 0.55;
uniform float churn : hint_range(0.0, 0.3) = 0.12;
uniform float bolts : hint_range(1.0, 6.0, 1.0) = 3.0;
// 0-2: cloud bright -> dark, 3: lightning, 4: flash glow
uniform vec4 colors[5] : source_color;
uniform float size = 4.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 5;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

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

// Distance from p to a jagged bolt from a to b.
float bolt(vec2 p, vec2 a, vec2 b, float salt) {
	vec2 ab = b - a;
	float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	vec2 side = normalize(vec2(-ab.y, ab.x));
	float zig = (noise(vec2(h * 14.0 + salt * 3.0, salt)) - 0.5) * 0.12 * sin(h * PI);
	return length(p - (a + ab * h + side * zig));
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	// Churning: the warp moves on a circle, so it comes back each loop.
	vec2 sway = vec2(cos(t), sin(t)) * churn;
	vec2 q = vec2(fbm(p * size + sway * size), fbm(p * size + vec2(4.1, 1.7) - sway * size));
	float cloud = fbm(p * size + q * 2.2);
	float edge = 1.0 - smoothstep(0.22, 0.48, length(p) + (q.x - 0.5) * 0.2);
	float v = cloud * edge + density * 0.3 - distance(uv, light_origin) * 0.15;
	vec4 col = vec4(0.0);
	if (v > 0.62) {
		col = colors[0];
	} else if (v > 0.5) {
		col = colors[1];
	} else if (v > 0.38 || (v > 0.3 && dith)) {
		col = colors[2];
	}
	// Bolts: each flashes once per loop at its own moment, lighting the cloud.
	for (int k = 0; k < 6; k++) {
		float fk = float(k);
		if (fk >= floor(bolts)) {
			break;
		}
		float flash = pow(max(0.0, sin(t + hash(fk + 1.0) * TAU)), 5.0);
		if (flash < 0.05) {
			continue;
		}
		vec2 a = (vec2(hash(fk + 2.0), hash(fk + 3.0)) - 0.5) * 0.5;
		vec2 b = (vec2(hash(fk + 4.0), hash(fk + 5.0)) - 0.5) * 0.5;
		float d = bolt(p, a, b, fk);
		// A side branch off the middle.
		vec2 mid = mix(a, b, 0.5);
		vec2 br = mid + (vec2(hash(fk + 6.0), hash(fk + 7.0)) - 0.5) * 0.25;
		d = min(d, bolt(p, mid, br, fk + 10.0));
		if (d < 0.012 * flash + 0.004) {
			col = colors[3];
		} else if (d < 0.06 * flash && col.a > 0.0 && dith) {
			col = colors[4];
		}
	}
	COLOR = col;
}
