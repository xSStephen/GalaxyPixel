shader_type canvas_item;
render_mode blend_mix;
// Binary planets: two worlds circling their shared centre, once per loop
// (time 0 -> 2*PI with time_speed 1). The nearer one passes in front.
// Drawn on a layer bigger than the main body (planet_scale = layer / body).

uniform float pixels : hint_range(10, 600) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float ratio : hint_range(0.3, 1.0) = 0.6;
uniform float gap : hint_range(1.0, 1.6) = 1.2; // distance at widest / sum of the radii
uniform float tilt : hint_range(0.0, 0.6) = 0.3;
// 0-3: big world light -> dark, 4-6: small world light -> dark, 7: shadow
uniform vec4 colors[8] : source_color;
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

// Shades a point `local` (body radius 1) of a world; turns `spin` tiles per loop.
vec4 world(vec2 local, float t, float offset, int first, int n, bool dith) {
	float z = sqrt(max(0.0, 1.0 - dot(local, local)));
	vec2 sph = local / (z + 1.0) * 0.5 + 0.5;
	float n1 = fbm(vec2(sph.x * size + t / PI * size + offset, sph.y * size));
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	// Light from the light's side, a little from the front.
	float lit = dot(vec3(local.x, local.y, z), normalize(vec3(light, 0.7)));
	float shade = (1.0 - lit) * 0.9 + (n1 - 0.5) * 0.7;
	if (dith && fract(shade * float(n)) > 0.8) {
		shade += 0.5 / float(n);
	}
	int idx = int(clamp(floor(shade * float(n)), 0.0, float(n - 1)));
	if (lit < -0.15) {
		return colors[7];
	}
	return colors[first + idx];
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = (uv - 0.5) * planet_scale; // body space, centred: the big world's radius is 0.5
	float t = time * time_speed;
	// Starts off the widest point, where the worlds swap front and back.
	float a = t + rotation + 0.3;
	// Shared centre of mass: the big world moves less.
	float r_big = 0.5;
	float r_small = 0.5 * ratio;
	float share = ratio * ratio * ratio / (1.0 + ratio * ratio * ratio);
	float separation = gap * (r_big + r_small);
	vec2 orbit = vec2(cos(a), sin(a) * tilt);
	vec2 c_big = -orbit * separation * share;
	vec2 c_small = orbit * separation * (1.0 - share);
	bool small_front = sin(a) > 0.0;
	vec4 col = vec4(0.0);
	vec2 lb = (p - c_big) / r_big;
	vec2 ls = (p - c_small) / r_small;
	bool in_big = dot(lb, lb) < 1.0;
	bool in_small = dot(ls, ls) < 1.0;
	if (in_small && (small_front || !in_big)) {
		col = world(ls, t * 2.0, 31.0, 4, 3, dith);
	} else if (in_big) {
		col = world(lb, t, 0.0, 0, 4, dith);
		// The small world's shadow on the big one when it's in front, towards the light.
		vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		if (small_front && distance(p, c_small - light * 0.08) < r_small * 1.02 && !in_small) {
			col = colors[7];
		}
	}
	COLOR = col;
}
