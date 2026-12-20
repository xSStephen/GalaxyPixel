shader_type canvas_item;
render_mode blend_mix;
// Asteroid base: a lumpy asteroid with glass domes, a landing pad, an antenna
// and blinking lights, tumbling slowly: one turn per loop (time 0 -> 2*PI with
// time_speed 1). Drawn on a layer a little bigger than the rock (planet_scale).

uniform float pixels : hint_range(10, 600) = 120.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float planet_scale = 1.2;
uniform float lumpiness : hint_range(0.0, 0.4) = 0.22;
uniform float domes : hint_range(1.0, 5.0, 1.0) = 3.0;
uniform float dome_size : hint_range(0.08, 0.25) = 0.15;
uniform float lights : hint_range(0.0, 1.0) = 0.5;
// 0-2: rock light -> dark, 3: dome glass, 4: dome glow, 5: lights, 6: metal
uniform vec4 colors[7] : source_color;
uniform float size = 5.0;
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

// The rock's outline radius in direction `a` (in the rock's own frame).
float outline(float a) {
	return 0.5 * (1.0 - lumpiness + lumpiness * fbm(vec2(a / TAU * 2.0 * round(size), 1.5)) * 1.6);
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	float t = time * time_speed;
	vec2 world = (uv - 0.5) * planet_scale; // the rock's radius is about 0.5
	// Into the rock's own frame: it tumbles once per loop.
	float a = rotation + t;
	vec2 p = vec2(world.x * cos(a) + world.y * sin(a), -world.x * sin(a) + world.y * cos(a));
	float r = length(p);
	float ang = atan(p.y, p.x);
	float edge = outline(ang);
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec4 col = vec4(0.0);

	// Antenna: a mast with a blinking tip, sticking out of the rock.
	float mast_a = hash(9.0) * TAU;
	vec2 mast_dir = vec2(cos(mast_a), sin(mast_a));
	float along = dot(p, mast_dir);
	float across = abs(p.x * mast_dir.y - p.y * mast_dir.x);
	float mast_base = outline(mast_a);
	if (along > mast_base - 0.05 && along < mast_base + 0.16 && across < 0.012) {
		col = colors[6];
	}
	if (distance(p, mast_dir * (mast_base + 0.17)) < 0.025 && sin(t * 3.0) > 0.0) {
		col = colors[5];
	}
	if (r < edge) {
		// Rock: lumpy shading from the light, in the world's frame so it stays put.
		float z = sqrt(max(0.0, 1.0 - (r / edge) * (r / edge)));
		float bump = fbm(p * size * 1.2 + 3.0);
		float lit = dot(normalize(vec3(world / edge, z)), normalize(vec3(light, 0.6))) + (bump - 0.5) * 0.5;
		col = lit > 0.45 ? colors[0] : (lit > 0.0 || (lit > -0.15 && dith) ? colors[1] : colors[2]);
		// Craters.
		vec2 cell = floor(p * 6.0);
		vec2 f = fract(p * 6.0) - 0.5;
		if (hash(dot(cell, vec2(7.0, 13.0))) < 0.15 && length(f) < 0.3) {
			col = colors[2];
		}
		// Landing pad: a metal square with corner lights.
		vec2 pad_c = vec2(cos(hash(5.0) * TAU), sin(hash(5.0) * TAU)) * 0.2;
		vec2 pd = abs(p - pad_c);
		if (max(pd.x, pd.y) < 0.07) {
			col = max(pd.x, pd.y) > 0.055 ? colors[6] : colors[1];
			if (pd.x > 0.055 && pd.y > 0.055 && sin(t * 2.0 + hash(6.0) * TAU) > 0.0) {
				col = colors[5];
			}
		}
		// Domes: glass bubbles near the edge, glowing inside.
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			if (fk >= floor(domes)) {
				break;
			}
			float da = hash(fk + 11.0) * TAU;
			vec2 dc = vec2(cos(da), sin(da)) * outline(da) * (0.55 + hash(fk + 12.0) * 0.3);
			float rad = dome_size * (0.6 + hash(fk + 13.0) * 0.5);
			float dd = distance(p, dc);
			if (dd < rad) {
				col = dd < rad * 0.75 ? colors[4] : colors[3];
				vec2 shine = dc + light * rad * 0.4;
				if (distance(p, shine) < rad * 0.25) {
					col = colors[0];
				}
			}
		}
		// Window lights scattered over the surface, blinking slowly.
		vec2 lc = floor(p * 14.0);
		float lh = hash(dot(lc, vec2(3.0, 17.0)) + 40.0);
		if (lh < lights * 0.12 && length(fract(p * 14.0) - 0.5) < 0.25 && sin(t + lh * 50.0) > -0.3) {
			col = colors[5];
		}
	}
	COLOR = col;
}
