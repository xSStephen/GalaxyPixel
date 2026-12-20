shader_type canvas_item;
render_mode blend_mix;
// Protostar: a newborn star hidden behind the edge of its dusty disk. Its
// light spills out above and below into two glowing lobes, and narrow jets
// shoot out along its axis with knots running up them. Everything repeats once
// per loop (time 0 -> 2*PI with time_speed 1). Drawn on a layer bigger than
// the disk (planet_scale = layer / body).

uniform float pixels : hint_range(10, 900) = 200.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.0;
uniform float disk_width : hint_range(0.3, 0.6) = 0.48;
uniform float disk_thickness : hint_range(0.04, 0.14) = 0.08;
uniform float lobes : hint_range(0.2, 0.6) = 0.38;
uniform float jet_length : hint_range(0.4, 1.0) = 0.9;
// 0: glow bright, 1: lobes, 2: lobes dim, 3: dust disk, 4: disk rim, 5: jets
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
	vec2 p = (uv - 0.5) * planet_scale;
	float c = cos(rotation);
	float s = sin(rotation);
	p = vec2(p.x * c + p.y * s, -p.x * s + p.y * c);
	vec4 col = vec4(0.0);
	vec2 sway = vec2(cos(t), sin(t)) * 0.05;
	float gas = fbm(p * size + sway * size);

	// Lobes: two glowing cones opening up and down from the star.
	float ay = abs(p.y);
	float cone = abs(p.x) / max(ay, 0.001);
	if (ay > 0.02 && ay < lobes * 1.6 && cone < 0.9 + gas * 0.4) {
		float v = (1.0 - ay / (lobes * 1.6)) * (1.0 - cone * 0.6) + (gas - 0.5) * 0.5;
		if (v > 0.45) {
			col = colors[1];
		} else if (v > 0.2 || (v > 0.08 && dith)) {
			col = colors[2];
		}
	}
	// Glow round the hidden star.
	float r = length(p);
	if (r < 0.14 && (r < 0.08 || dith)) {
		col = colors[0];
	}
	// Jets: narrow, with knots running outward (each reaches the end once per loop).
	if (ay > 0.05 && ay < jet_length && abs(p.x) < 0.012 + ay * 0.02) {
		float knot = fract(ay / jet_length * 4.0 - t / TAU * 4.0);
		col = knot < 0.25 ? colors[0] : colors[5];
		if (ay > jet_length * 0.8 && !dith) {
			col = vec4(0.0);
		}
	}
	// The dust disk, edge-on: a dark lane, flared at the ends, lit along its rims.
	float thick = disk_thickness * (1.0 + abs(p.x) / disk_width * 0.8) + (gas - 0.5) * 0.02;
	if (abs(p.x) < disk_width && abs(p.y) < thick) {
		col = abs(p.y) > thick * 0.7 ? colors[4] : colors[3];
		// A few clumps of dust turn with the disk.
		float clump = fbm(vec2(p.x * size * 3.0 - t / PI * size, p.y * size * 6.0));
		if (clump > 0.65 && abs(p.y) < thick * 0.7) {
			col = colors[4];
		}
	} else if (abs(p.x) < disk_width * 1.1 && abs(p.y) < thick * 1.4 && dith) {
		col = colors[3];
	}
	COLOR = col;
}
