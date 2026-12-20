shader_type canvas_item;
render_mode blend_mix;
// Pulsar: a tiny, blazing neutron star with two beams sweeping round a tilted
// axis like a lighthouse. When a beam points at us the star flashes. Drawn on
// a layer bigger than the body (planet_scale = layer / body). One or two turns
// per loop (time 0 -> 2*PI with time_speed 1 or 2).

uniform float pixels : hint_range(10, 600) = 250.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 2.5;
uniform float core : hint_range(0.05, 0.3) = 0.14;
uniform float axis_tilt : hint_range(0.0, 1.5) = 0.5;
uniform float beam_angle : hint_range(0.1, 1.5) = 0.8;
uniform float beam_width : hint_range(0.02, 0.3) = 0.09;
uniform float beam_length : hint_range(0.3, 1.2) = 1.05;
uniform float nebula : hint_range(0.0, 1.0) = 0.5;
// 0: core, 1: core edge, 2: glow, 3: beam bright, 4: beam faint, 5: nebula
uniform vec4 colors[6] : source_color;
uniform float size = 6.0;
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
	vec2 p = (uv - 0.5) * planet_scale; // body space, centred
	float t = time * time_speed;

	// The beam's direction in 3D: it circles the spin axis, which leans towards us.
	vec3 m = vec3(sin(beam_angle) * cos(t), cos(beam_angle), sin(beam_angle) * sin(t));
	m = vec3(m.x, m.y * cos(axis_tilt) - m.z * sin(axis_tilt), m.y * sin(axis_tilt) + m.z * cos(axis_tilt));
	float c = cos(rotation);
	float s = sin(rotation);
	vec2 m2 = vec2(m.x * c - m.y * s, m.x * s + m.y * c);
	float reach = length(m2); // short when the beam points at (or away from) us
	float flash = pow(abs(m.z), 6.0);

	vec4 col = vec4(0.0);
	// A wisp of nebula the pulsar lights up, drifting with the turns.
	float r = length(p);
	if (nebula > 0.0 && r > core) {
		float neb = fbm(p * size * 0.5 + vec2(t / 3.14159 * size, 0.0)) * (1.0 - smoothstep(0.3, 1.2, r));
		if (neb > 0.55 - nebula * 0.25 && dith) {
			col = colors[5];
		}
	}
	// Beams, both ways along the axis, fading with distance.
	if (reach > 0.01) {
		vec2 dir = m2 / reach;
		for (int k = 0; k < 2; k++) {
			vec2 bd = k == 0 ? dir : -dir;
			float along = dot(p, bd);
			float across = abs(p.x * bd.y - p.y * bd.x);
			float len = beam_length * reach;
			float w = beam_width * (0.3 + along / max(len, 0.01));
			if (along > 0.0 && along < len && across < w) {
				float k2 = along / len + across / w * 0.5;
				if (k2 < 0.55) {
					col = colors[3];
				} else if (k2 < 1.0 && (dith || k2 < 0.75)) {
					col = colors[4];
				}
			}
		}
	}
	// Glow and core; the glow swells in a flash.
	float glow_r = core * (1.8 + flash * 1.6);
	if (r < glow_r && (r < glow_r * 0.7 || dith)) {
		col = colors[2];
	}
	if (r < core) {
		col = r < core * (0.55 + flash * 0.3) ? colors[0] : colors[1];
	}
	COLOR = col;
}
