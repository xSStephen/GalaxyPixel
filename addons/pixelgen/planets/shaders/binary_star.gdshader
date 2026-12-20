shader_type canvas_item;
render_mode blend_mix;
// Binary star: a big, cool star and a small, hot one circling each other. Gas
// streams off the big star into a bright disk round the small one. One orbit
// per loop (time 0 -> 2*PI with time_speed 1). Drawn on a layer bigger than
// the big star (planet_scale = layer / body; the big star's radius is 0.5).

uniform float pixels : hint_range(10, 900) = 300.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 3.0;
uniform float ratio : hint_range(0.15, 0.6) = 0.3;
uniform float gap : hint_range(1.1, 2.0) = 1.5;
uniform float tilt : hint_range(0.1, 0.6) = 0.3;
uniform float stream : hint_range(10.0, 60.0, 1.0) = 40.0;
// 0-1: big star (light, dark), 2: small star, 3: its glow, 4-5: gas (bright, dim), 6: disk
uniform vec4 colors[7] : source_color;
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
	vec2 p = (uv - 0.5) * planet_scale;
	float t = time * time_speed;
	// Starts off the widest point, where the stars swap front and back.
	float a = t + rotation + 0.3;
	float r_big = 0.5;
	float r_small = 0.5 * ratio;
	float separation = gap * (r_big + r_small);
	float share = 0.25; // the big star is heavier, so it moves less
	vec2 orbit = vec2(cos(a), sin(a) * tilt);
	vec2 c_big = -orbit * separation * share;
	vec2 c_small = orbit * separation * (1.0 - share);
	bool small_front = sin(a) > 0.0;
	vec4 col = vec4(0.0);

	// The disk round the small star, flattened like the orbit.
	vec2 dq = p - c_small;
	vec2 dd = vec2(dq.x, dq.y / tilt);
	float dr = length(dd);
	vec4 disk = vec4(0.0);
	if (dr > r_small * 1.3 && dr < r_small * 3.2) {
		float ang = atan(dd.y, dd.x);
		float swirl = fbm(vec2((ang - t * 2.0) / TAU * 2.0 * round(size), dr * size * 3.0));
		float k = (dr - r_small * 1.3) / (r_small * 1.9);
		if ((1.0 - k) * 0.7 + swirl * 0.5 > 0.55 || (dith && (1.0 - k) * 0.7 + swirl * 0.5 > 0.4)) {
			disk = colors[6];
		}
	}
	// The stream: gas pulled off the big star's near side, curling into the disk.
	vec4 gas = vec4(0.0);
	vec2 dir = normalize(c_small - c_big);
	vec2 side = vec2(-dir.y, dir.x);
	for (int j = 0; j < 60; j++) {
		float fj = float(j);
		if (fj >= stream) {
			break;
		}
		float u = fract(hash(fj + 1.0) + t / TAU * 2.0);
		vec2 start = c_big + dir * r_big * 0.95;
		vec2 end = c_small + side * r_small * 2.2;
		vec2 pos = mix(start, end, u) + side * sin(u * PI) * separation * 0.25 + side * (hash(fj + 2.0) - 0.5) * 0.04;
		if (distance(p, pos) < 0.03 + 0.02 * (1.0 - u)) {
			gas = u < 0.5 ? colors[4] : colors[5];
		}
	}
	// Big star: boiling surface, darker towards the edge.
	vec2 lb = (p - c_big) / r_big;
	float rb = dot(lb, lb);
	vec4 big = vec4(0.0);
	if (rb < 1.0) {
		float z = sqrt(1.0 - rb);
		vec2 sph = lb / (z + 1.0) * 0.5 + 0.5;
		float boil = fbm(vec2(sph.x * size + t / PI * size, sph.y * size));
		big = (boil * 0.8 + z * 0.6 > 0.75 || (dith && boil * 0.8 + z * 0.6 > 0.65)) ? colors[0] : colors[1];
	}
	// Small star: a hot point in its glow.
	float rs = length(p - c_small) / r_small;
	vec4 small = vec4(0.0);
	if (rs < 1.6 && (rs < 1.25 || dith)) {
		small = colors[3];
	}
	if (rs < 1.0) {
		small = colors[2];
	}
	// Back to front: whichever star is behind, then the gas, then the one in front.
	if (small_front) {
		col = big;
		if (gas.a > 0.0) col = gas;
		if (disk.a > 0.0 && (dd.y > 0.0 || big.a == 0.0)) col = disk;
		if (small.a > 0.0) col = small;
		if (disk.a > 0.0 && dd.y > 0.0) col = disk;
	} else {
		if (disk.a > 0.0) col = disk;
		if (small.a > 0.0) col = small;
		if (gas.a > 0.0) col = gas;
		if (big.a > 0.0) col = big;
	}
	COLOR = col;
}
