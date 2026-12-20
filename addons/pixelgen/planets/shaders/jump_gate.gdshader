shader_type canvas_item;
render_mode blend_mix;
// Jump gate: a giant ring structure seen at a tilt. Lights race round its
// segmented hull, and inside it an energy field swirls and ripples inward.
// Everything repeats once per loop (time 0 -> 2*PI with time_speed 1). Fills
// its frame (gate radius 0.46).

uniform float pixels : hint_range(10, 600) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.15;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float flatten : hint_range(0.3, 1.0) = 0.62;
uniform float thickness : hint_range(0.03, 0.12) = 0.07;
uniform float segments : hint_range(4.0, 24.0, 1.0) = 12.0;
uniform float field : hint_range(0.0, 1.0) = 0.7;
uniform float ripples : hint_range(1.0, 6.0, 1.0) = 3.0;
// 0-1: hull (light, dark), 2: running lights, 3-5: field bright -> dark
uniform vec4 colors[6] : source_color;
uniform float size = 5.0;
uniform int OCTAVES : hint_range(0, 20, 1) = 3;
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
	vec2 q = vec2(p.x / flatten, p.y); // into the gate's plane (it is turned about its upright axis)
	float r = length(q);
	float ang = atan(q.y, q.x);
	float R = 0.46;
	vec4 col = vec4(0.0);
	vec4 hull = vec4(0.0);

	if (r > R - thickness && r < R) {
		float k = (r - (R - thickness)) / thickness;
		float nseg = floor(segments);
		float seg = fract(ang / TAU * nseg);
		hull = (k > 0.5 ? colors[0] : colors[1]);
		if (seg < 0.1) {
			hull = colors[1];
		}
		// Running lights: chase round the gate twice per loop.
		float chase = fract(ang / TAU * nseg - t / TAU * 2.0);
		if (k > 0.3 && k < 0.7 && chase > 0.8) {
			hull = colors[2];
		}
	}
	// The field inside: swirling and rippling inward.
	if (r < R - thickness) {
		float rr = r / (R - thickness);
		float swirl = fbm(vec2((ang + t) / TAU * 2.0 * round(size), rr * size * 1.5));
		float ripple = fract(rr * floor(ripples) + t / TAU * floor(ripples));
		float v = swirl * field + (1.0 - rr) * 0.45 + (ripple < 0.15 ? 0.2 : 0.0);
		if (v > 0.85) {
			col = colors[3];
		} else if (v > 0.6) {
			col = colors[4];
		} else if (v > 0.38 || dith) {
			col = colors[5];
			col.a = v > 0.38 ? 1.0 : 0.6;
		}
	}
	if (hull.a > 0.0) {
		col = hull;
	}
	COLOR = col;
}
