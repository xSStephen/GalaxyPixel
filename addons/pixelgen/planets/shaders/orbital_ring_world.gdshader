shader_type canvas_item;
render_mode blend_mix;
// Orbital ring world: a living planet circled by an artificial ring at its
// equator, with space elevators running down to the surface. The planet, the
// ring's lights and the elevators turn together once per loop (time 0 -> 2*PI
// with time_speed 1). Drawn on a layer bigger than the planet (planet_scale).

uniform float pixels : hint_range(10, 600) = 150.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.25;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.5;
uniform float tilt : hint_range(0.1, 0.9) = 0.35;
uniform float ring_radius : hint_range(1.1, 1.45) = 1.3;
uniform float elevators : hint_range(2.0, 8.0, 1.0) = 4.0;
uniform float land : hint_range(0.0, 1.0) = 0.5;
// 0: ocean, 1-2: land (lit, dark), 3: clouds, 4-5: ring (light, dark), 6: lights
uniform vec4 colors[7] : source_color;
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

// A point of the planet frame (y up the spin axis) seen on screen: tipped
// towards us by `tilt`, then turned by `rotation`. Returns (x, y, depth).
vec3 to_screen(vec3 v) {
	vec3 w = vec3(v.x, v.y * cos(tilt) - v.z * sin(tilt), v.y * sin(tilt) + v.z * cos(tilt));
	float c = cos(rotation);
	float s = sin(rotation);
	return vec3(w.x * c - w.y * s, -(w.x * s + w.y * c), w.z);
}

// Distance from p to the segment a-b.
float segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - a - ab * h);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 p = (uv - 0.5) * planet_scale * 2.0; // planet radius 1
	float r2 = dot(p, p);
	vec4 col = vec4(0.0);

	// The ring, as a band of points round the equator: find the angle whose
	// screen position is nearest this pixel, front and back separately.
	vec4 ring_back = vec4(0.0);
	vec4 ring_front = vec4(0.0);
	// Screen, y up, with the screen turn undone: the ring is the ellipse
	// (R sin a, -R cos a sin(tilt)), nearer to us where cos a > 0.
	float c0 = cos(rotation);
	float s0 = sin(rotation);
	vec2 up_p = vec2(p.x, -p.y);
	vec2 q0 = vec2(up_p.x * c0 + up_p.y * s0, -up_p.x * s0 + up_p.y * c0);
	float sx = q0.x / ring_radius;
	if (abs(sx) < 1.0) {
		for (int k = 0; k < 2; k++) {
			float cs = sqrt(1.0 - sx * sx) * (k == 0 ? -1.0 : 1.0); // k 0: far side
			float y_ring = -ring_radius * cs * sin(tilt);
			float band = abs(q0.y - y_ring);
			if (band < 0.04 + 0.03 * cos(tilt)) {
				float ang = atan(sx, cs);
				float seg = fract((ang + t) / TAU * 32.0);
				vec4 rc = seg < 0.12 ? colors[5] : colors[4];
				if (seg > 0.45 && seg < 0.55 && band < 0.02) {
					rc = colors[6];
				}
				if (k == 0) {
					ring_back = rc;
				} else {
					ring_front = rc;
				}
			}
		}
	}
	col = ring_back;

	// The planet.
	if (r2 < 1.0) {
		// Back from the screen into the planet frame.
		float c = cos(rotation);
		float s = sin(rotation);
		vec2 q = vec2(p.x * c + (-p.y) * s, -p.x * s + (-p.y) * c);
		vec3 w = vec3(q, sqrt(1.0 - r2));
		vec3 v = vec3(w.x, w.y * cos(tilt) + w.z * sin(tilt), -w.y * sin(tilt) + w.z * cos(tilt));
		float lon = atan(v.x, v.z) + t;
		float lat = asin(clamp(v.y, -1.0, 1.0));
		vec2 g = vec2(lon / TAU * 2.0 * round(size), (lat / PI + 0.5) * size);
		float height = fbm(g);
		vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
		float lit = dot(vec3(p.x, -p.y, sqrt(1.0 - r2)), normalize(vec3(light.x, -light.y, 0.6)));
		col = height > land ? (lit > 0.1 ? colors[1] : colors[2]) : colors[0];
		float cloud = fbm(vec2(g.x * 2.0 + t / PI * size * 2.0, g.y * 2.0 + 6.0));
		if (cloud > 0.66) {
			col = colors[3];
		}
		if (lit < -0.1 && dith) {
			col = col * vec4(0.6, 0.6, 0.75, 1.0);
		}
	}
	// Elevators: tethers from the equator up to the ring, turning with the planet.
	for (int e = 0; e < 8; e++) {
		float fe = float(e);
		if (fe >= floor(elevators)) {
			break;
		}
		float lon_e = fe / floor(elevators) * TAU - t;
		vec3 base = to_screen(vec3(sin(lon_e), 0.0, cos(lon_e)));
		vec3 top = to_screen(vec3(sin(lon_e), 0.0, cos(lon_e)) * ring_radius);
		bool visible = base.z > 0.0 || r2 > 1.0;
		if (visible && segment(p, base.xy, top.xy) < 0.018) {
			col = colors[4];
		}
	}
	if (ring_front.a > 0.0) {
		col = ring_front;
	}
	COLOR = col;
}
