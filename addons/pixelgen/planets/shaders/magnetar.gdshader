shader_type canvas_item;
render_mode blend_mix;
// Magnetar: a tiny, ferociously magnetic star wrapped in huge loops of its
// field. As it spins, the loops turn with it and pulses of light race along
// them; now and then a starquake flares. One spin per loop (time 0 -> 2*PI with
// time_speed 1). Drawn on a layer bigger than the star (planet_scale).

uniform float pixels : hint_range(10, 900) = 250.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.5;
uniform float star : hint_range(0.05, 0.25) = 0.12;
uniform float loops : hint_range(2.0, 6.0, 1.0) = 4.0;
uniform float reach : hint_range(0.5, 1.2) = 1.0;
uniform float axis_tilt : hint_range(0.0, 0.8) = 0.35;
// 0: core, 1: surface, 2: field bright, 3: field dim, 4: flares
uniform vec4 colors[5] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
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

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec4 col = vec4(0.0);

	// The magnetic axis leans and swings round as the star spins, so the loops
	// widen and narrow: the field seen side-on is squeezed by cos(swing).
	float squeeze = mix(1.0, abs(cos(t)), axis_tilt * 1.2);
	vec2 q = vec2(p.x / max(squeeze, 0.15), p.y);
	float r = length(q);
	float theta = atan(q.x, q.y); // 0 along the axis (up), PI/2 at the equator
	float sin2 = sin(theta) * sin(theta);
	// Field lines of a dipole: r = L sin^2(theta), for a few shells L.
	float nl = floor(loops);
	for (int k = 0; k < 6; k++) {
		float fk = float(k);
		if (fk >= nl) {
			break;
		}
		float L = mix(star * 2.2, reach, (fk + 1.0) / nl);
		float line = abs(r - L * sin2);
		float w = 0.012 + 0.008 * (1.0 - fk / nl);
		if (line < w && r > star) {
			// Pulses run along the loops from pole to pole, twice per loop.
			float along = theta / PI;
			float pulse = fract(along * 2.0 - t / TAU * 2.0 + hash(fk));
			col = pulse < 0.2 ? colors[2] : colors[3];
		}
	}
	// Starquake: a burst of light flares from one point once per loop.
	float quake = pow(max(0.0, sin(t + hash(9.0) * TAU)), 16.0);
	float qa = hash(10.0) * TAU;
	vec2 qdir = vec2(cos(qa), sin(qa));
	float qr = length(p);
	if (quake > 0.05 && qr > star && qr < star + quake * 0.5) {
		float spread = abs(dot(normalize(p + vec2(0.0001)), vec2(-qdir.y, qdir.x)));
		if (dot(normalize(p + vec2(0.0001)), qdir) > 0.0 && spread < 0.35 * quake && dith) {
			col = colors[4];
		}
	}
	// The star: tiny, blazing, with a little glow.
	float rs = length(p);
	if (rs < star * 1.8 && (rs < star * 1.3 || dith)) {
		col = colors[1];
	}
	if (rs < star) {
		float hot = fbm(vec2(atan(p.y, p.x) / TAU * 2.0 * round(size) + t / PI * size, rs * size * 4.0));
		col = hot > 0.45 ? colors[0] : colors[1];
	}
	COLOR = col;
}
