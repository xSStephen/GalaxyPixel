shader_type canvas_item;
render_mode blend_mix;
// Devoured planet: a world being pulled apart by a black hole. Its near side
// is torn ragged and glowing, and a stream of rubble spirals off it into the
// hole's bright accretion disk. Everything turns once per loop (time 0 -> 2*PI
// with time_speed 1). Drawn on a layer bigger than the planet (planet_scale).

uniform float pixels : hint_range(10, 900) = 300.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 3.0;
uniform float hole : hint_range(0.1, 0.4) = 0.22;
uniform float disk_outer : hint_range(0.4, 1.2) = 0.85;
uniform float flatten : hint_range(0.15, 0.6) = 0.3;
uniform float distance_to_hole : hint_range(0.8, 1.6) = 1.15;
uniform float tear : hint_range(0.0, 0.5) = 0.25;
uniform float rubble : hint_range(10.0, 60.0, 1.0) = 36.0;
// 0: hole, 1: photon rim, 2-4: disk bright -> dark, 5-7: planet light -> dark
uniform vec4 colors[8] : source_color;
uniform float size = 6.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 4;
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

// The disk: bright towards the hole, swirling; `front` picks the near or far half.
vec4 disk_at(vec2 q, float t, bool dith) {
	float r = length(q);
	if (r < hole * 1.3 || r > disk_outer) {
		return vec4(0.0);
	}
	float ang = atan(q.y, q.x);
	float k = (r - hole * 1.3) / (disk_outer - hole * 1.3);
	float swirl = fbm(vec2((ang - t * 2.0) / TAU * 2.0 * round(size), r * size * 2.0));
	float v = (1.0 - k) * 0.8 + swirl * 0.5;
	if (v > 0.85) {
		return colors[2];
	} else if (v > 0.6) {
		return colors[3];
	} else if (v > 0.4 || (v > 0.28 && dith)) {
		return colors[4];
	}
	return vec4(0.0);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	float c = cos(rotation);
	float s = sin(rotation);
	// Body space: the planet's radius is 0.5. The hole sits left of centre, the planet right.
	vec2 p = (uv - 0.5) * planet_scale;
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 hole_c = vec2(-distance_to_hole * 0.42, 0.1);
	vec2 planet_c = vec2(distance_to_hole * 0.58, -0.15);
	vec2 q = p - hole_c;
	vec2 qd = vec2(q.x, q.y / flatten); // into the disk's plane
	vec4 col = vec4(0.0);

	// Far half of the disk, then the hole and its rim, then the near half.
	if (qd.y < 0.0) {
		col = disk_at(qd, t, dith);
	}
	float rh = length(q);
	if (rh < hole * 1.12) {
		col = rh < hole ? colors[0] : colors[1];
	}
	// Light bent over the top of the hole: a thin arc of the far disk.
	if (rh > hole * 1.12 && rh < hole * 1.35 && q.y < 0.0 && dith) {
		col = colors[2];
	}
	if (qd.y >= 0.0) {
		vec4 front = disk_at(qd, t, dith);
		if (front.a > 0.0) {
			col = front;
		}
	}

	// The stream: rubble flowing from the planet round into the disk, once per loop.
	vec2 from = planet_c - hole_c;
	float r0 = length(from);
	float a0 = atan(from.y / flatten, from.x);
	for (int j = 0; j < 60; j++) {
		float fj = float(j);
		if (fj >= rubble) {
			break;
		}
		float u = fract(hash(fj + 1.0) + t / TAU);
		float rr = mix(r0, disk_outer * 0.75, u);
		float aa = a0 + u * PI * 1.4 + (hash(fj + 2.0) - 0.5) * 0.25 * (1.0 - u);
		vec2 pos = hole_c + vec2(cos(aa), sin(aa) * flatten) * rr;
		float rad = (0.025 + hash(fj + 3.0) * 0.035) * (1.0 - u * 0.6);
		if (distance(p, pos) < rad) {
			col = u > 0.6 ? colors[3] : (hash(fj + 4.0) > 0.5 ? colors[6] : colors[7]);
		}
	}

	// The planet: rock that turns, torn ragged and glowing on the side facing the hole.
	vec2 lp = (p - planet_c) / 0.5;
	vec2 to_hole = normalize(hole_c - planet_c);
	float facing = max(0.0, dot(normalize(lp + vec2(0.0001)), to_hole));
	float ang_p = atan(lp.y, lp.x);
	float rag = fbm(vec2(ang_p / TAU * 2.0 * round(size), 3.0)) - 0.5;
	float edge = 1.0 - facing * facing * tear * (0.6 + rag * 1.6);
	float r2 = dot(lp, lp);
	if (r2 < edge * edge) {
		float z = sqrt(max(0.0, 1.0 - r2));
		vec2 sph = lp / (z + 1.0) * 0.5 + 0.5;
		float rock = fbm(vec2(sph.x * size + t / PI * size, sph.y * size));
		vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		float lit = dot(vec3(lp, z), normalize(vec3(light, 0.6)));
		float shade = (1.0 - lit) * 0.8 + (rock - 0.5) * 0.6;
		col = shade < 0.55 ? colors[5] : (shade < 0.95 ? colors[6] : colors[7]);
		// Glowing wounds near the torn edge.
		if (sqrt(r2) > edge - 0.18 && facing > 0.3) {
			col = rock > 0.5 ? colors[2] : colors[3];
		}
	}
	COLOR = col;
}
