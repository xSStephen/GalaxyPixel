shader_type canvas_item;
render_mode blend_mix;
// Einstein ring: a galaxy whose gravity bends the light of another one far
// behind it into a glowing ring of arcs and bright knots. The knots shimmer
// round the ring once per loop (time 0 -> 2*PI with time_speed 1). Fills its
// frame.

uniform float pixels : hint_range(10, 1000) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float radius : hint_range(0.18, 0.4) = 0.3;
uniform float squash : hint_range(0.6, 1.0) = 0.85;
uniform float arcs : hint_range(1.0, 4.0, 1.0) = 2.0;
uniform float gaps : hint_range(0.0, 0.6) = 0.3;
uniform float stars : hint_range(0.0, 1.0) = 0.4;
// 0: lens core, 1: lens halo, 2-4: arcs bright -> dim, 5: background stars
uniform vec4 colors[6] : source_color;
uniform float size = 5.0;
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
	vec2 p = uv - 0.5;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	p.y /= squash;
	float r = length(p);
	float ang = atan(p.y, p.x);
	vec4 col = vec4(0.0);

	// Far background stars, a few, twinkling.
	vec2 cell = floor(uv * pixels / 5.0);
	float h = rand(cell * 0.41 + vec2(2.3, 0.7));
	if (h < stars * 0.1 && mod(floor(uv * pixels), 5.0) == vec2(2.0) && sin(t + h * 60.0) > 0.0) {
		col = colors[5];
	}
	// The arcs: the ring, broken into a few arcs by gaps, thicker in the middle
	// of each arc, with knots that shimmer round it.
	float na = floor(arcs);
	float arc_pos = fract(ang / TAU * na + 0.25);
	float arc_shape = sin(arc_pos * PI); // 0 at the gaps, 1 mid-arc
	float knots = fbm(vec2((ang - t) / TAU * 2.0 * round(size), r * size * 3.0));
	float thick = 0.035 * (arc_shape - gaps) / max(1.0 - gaps, 0.01) + knots * 0.02;
	float off = abs(r - radius - (knots - 0.5) * 0.02);
	if (arc_shape > gaps && off < thick) {
		float v = 1.0 - off / max(thick, 0.001) + knots * 0.4;
		col = v > 0.9 ? colors[2] : (v > 0.55 ? colors[3] : colors[4]);
	} else if (arc_shape > gaps * 0.7 && off < thick + 0.02 && dith) {
		col = colors[4];
	}
	// The lens galaxy in the middle: a soft, slightly elongated glow.
	float lr = length(vec2(p.x, p.y * 1.3));
	float fuzz = fbm(p * size * 2.0 + 3.0);
	if (lr < 0.13 + fuzz * 0.03 && (lr < 0.07 || dith)) {
		col = colors[1];
	}
	if (lr < 0.04 + fuzz * 0.015) {
		col = colors[0];
	}
	COLOR = col;
}
