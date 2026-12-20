shader_type canvas_item;
render_mode blend_mix;
// Crystal world: a sphere of flat crystal facets (cells on the sphere), each lit
// as a flat face, with bright edges and glints. The planet turns once per loop
// (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform float dither_size : hint_range(0.0, 10.0) = 2.0;
uniform bool should_dither = true;
uniform float facets : hint_range(8.0, 60.0, 1.0) = 26.0;
uniform float edge_width : hint_range(0.0, 0.2) = 0.05;
uniform float glints : hint_range(0.0, 1.0) = 0.35;
// 0-3: crystal light -> dark, 4: edge light, 5: second crystal tint
uniform vec4 colors[6] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

// Point i of a jittered Fibonacci sphere: evenly spread cell centres.
vec3 cell_point(float i, float n) {
	float y = 1.0 - (i + 0.5 + (hash(i) - 0.5) * 0.6) / n * 2.0;
	float rad = sqrt(max(0.0, 1.0 - y * y));
	float phi = i * 2.39996 + (hash(i + 31.0) - 0.5) * 0.8;
	return normalize(vec3(cos(phi) * rad, y, sin(phi) * rad));
}

mat3 spin_y(float a) {
	return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
}

mat3 tilt_z(float a) {
	return mat3(vec3(cos(a), sin(a), 0.0), vec3(-sin(a), cos(a), 0.0), vec3(0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV);
	vec2 c = uv * 2.0 - 1.0;
	float rr = dot(c, c);
	float a = step(length(uv - vec2(0.5)), 0.49999);
	if (rr >= 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec3 n_view = vec3(c.x, -c.y, sqrt(1.0 - rr));
		mat3 world = spin_y(time * time_speed) * tilt_z(rotation);
		vec3 n = transpose(world) * n_view;

		// Nearest and second-nearest facet centre.
		float best = -2.0;
		float second = -2.0;
		float best_i = 0.0;
		float nf = floor(facets);
		int count = int(nf);
		for (int i = 0; i < 60; i++) {
			if (i >= count) {
				break;
			}
			float d = dot(n, cell_point(float(i), nf));
			if (d > best) {
				second = best;
				best = d;
				best_i = float(i);
			} else if (d > second) {
				second = d;
			}
		}

		// Light each facet as a flat face.
		vec3 face = world * cell_point(best_i, nf);
		vec3 light = normalize(vec3(light_origin.x * 2.0 - 1.0, -(light_origin.y * 2.0 - 1.0), 0.75));
		float lit = clamp(dot(face, light), 0.0, 1.0);
		float level = lit * 3.2 + hash(best_i + 7.0) * 0.6;
		if (should_dither && dith && fract(level) > 0.75) {
			level += 0.5;
		}
		int idx = 3 - int(clamp(floor(level), 0.0, 3.0));
		vec4 col = colors[idx];
		if (hash(best_i + 13.0) > 0.7 && idx < 3) {
			col = mix(col, colors[5], 0.6);
		}

		// Edges between facets catch the light on the lit side.
		if (best - second < edge_width * 0.35) {
			col = lit > 0.45 ? colors[4] : colors[3];
		}

		// Glints: a few lit facets flash once per loop.
		float g = hash(best_i + 21.0);
		float pulse = pow(max(0.0, sin(time * time_speed + g * 6.28318)), 30.0);
		if (g < glints * 0.4 && lit > 0.5 && pulse > 0.5 && best - second < edge_width) {
			col = vec4(1.0);
		}
		COLOR = vec4(col.rgb, a * col.a);
	}
}
