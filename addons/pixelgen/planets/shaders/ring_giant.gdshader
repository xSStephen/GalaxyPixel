shader_type canvas_item;
render_mode blend_mix;
// Ring giant: a gas giant inside a huge, many-banded ring system with gaps.
// The rings pass behind the planet at the back and in front at the front, and
// the planet's shadow falls across them. The bands and the ring grain turn
// once per loop (time 0 -> 2*PI with time_speed 1). Drawn on a layer bigger
// than the planet (planet_scale = layer / planet; the planet's radius is 0.5).

uniform float pixels : hint_range(10, 900) = 300.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.35;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 3.0;
uniform float flatten : hint_range(0.12, 0.5) = 0.26;
uniform float inner : hint_range(0.55, 0.9) = 0.65;
uniform float outer : hint_range(0.9, 1.45) = 1.35;
uniform float gaps : hint_range(0.0, 1.0) = 0.45;
uniform float bands : hint_range(4.0, 14.0) = 8.0;
// 0-2: planet bands light -> dark, 3-5: rings light -> dark, 6: shadow
uniform vec4 colors[7] : source_color;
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

// The rings at point q (in the ring plane, planet centre at 0).
vec4 rings_at(vec2 q, float t, bool dith) {
	float r = length(q);
	if (r < inner || r > outer) {
		return vec4(0.0);
	}
	float k = (r - inner) / (outer - inner);
	// Bands and gaps depend on radius only; a fine grain turns with the rings.
	float density = noise(vec2(k * 24.0, 0.5)) * 0.7 + noise(vec2(k * 60.0, 2.5)) * 0.3;
	if (density < gaps * 0.55) {
		return vec4(0.0);
	}
	float ang = atan(q.y, q.x);
	float grain = fbm(vec2((ang - t) / TAU * 2.0 * round(size), r * size * 4.0));
	float v = density + (grain - 0.5) * 0.3;
	vec4 c = v > 0.7 ? colors[3] : (v > 0.5 ? colors[4] : colors[5]);
	if (v < 0.45 && !dith) {
		return vec4(0.0);
	}
	return c;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec2 q = vec2(p.x, p.y / flatten); // into the ring plane
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec2 light_r = vec2(light.x * c + light.y * s, -light.x * s + light.y * c);
	vec4 col = vec4(0.0);
	vec4 ring = rings_at(q, t, dith);
	// The planet's shadow on the rings: behind it, away from the light.
	if (ring.a > 0.0) {
		float behind = dot(q, -light_r);
		float aside = abs(q.x * light_r.y - q.y * light_r.x);
		if (behind > 0.0 && aside < 0.5) {
			ring = colors[6];
		}
	}
	bool in_planet = dot(p, p) < 0.25;
	// Back half of the rings (above the planet's centre on screen) first.
	if (q.y < 0.0 && ring.a > 0.0) {
		col = ring;
	}
	if (in_planet) {
		float z = sqrt(1.0 - dot(p, p) * 4.0);
		float lon = atan(p.x * 2.0, z) + t;
		float lat = asin(clamp(p.y * 2.0, -1.0, 1.0));
		float turb = fbm(vec2(lon / TAU * 2.0 * round(size), lat * size));
		float band = 0.5 + 0.5 * sin(lat * bands + turb * 3.0);
		vec2 lp = vec2(light_r.x, light_r.y);
		float lit = dot(vec3(p * 2.0, z), normalize(vec3(lp, 0.6)));
		float shade = (1.0 - lit) * 0.7 + band * 0.45;
		col = shade < 0.5 ? colors[0] : (shade < 0.85 ? colors[1] : colors[2]);
		// The rings' shadow: a thin band across the planet.
		if (abs(p.y + light_r.y * 0.15) < 0.03 && lit > 0.0) {
			col = colors[6];
		}
	}
	// Front half of the rings, over the planet.
	if (q.y >= 0.0 && ring.a > 0.0) {
		col = ring;
	}
	COLOR = col;
}
