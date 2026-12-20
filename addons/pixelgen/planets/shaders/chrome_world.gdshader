shader_type canvas_item;
render_mode blend_mix;
// Chrome world: a mirror-smooth metal planet. It reflects the sky (light above,
// dark below), the stars and a hard highlight of the light. Panel seams turn
// across it once per loop (time 0 -> 2*PI with time_speed 1).

uniform float pixels : hint_range(10, 300) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.3;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float seams : hint_range(0.0, 24.0, 1.0) = 8.0;
uniform float horizon : hint_range(-0.5, 0.5) = 0.05;
uniform float stars : hint_range(0.0, 1.0) = 0.4;
uniform float shine : hint_range(0.8, 0.999) = 0.96;
// 0: highlight, 1-3: sky light -> dark, 4: ground reflection, 5: seams, 6: stars
uniform vec4 colors[7] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash3(vec3 v) {
	return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719)) + seed) * 43758.5453);
}

bool dither(vec2 uv1, vec2 uv2) {
	return mod(uv1.x + uv2.y, 2.0 / pixels) <= 1.0 / pixels;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	bool dith = dither(uv, UV) || !should_dither;
	vec2 p = uv * 2.0 - 1.0;
	float r2 = dot(p, p);
	vec4 col = vec4(0.0);
	if (r2 < 1.0) {
		float t = time * time_speed;
		vec3 n = vec3(p.x, -p.y, sqrt(1.0 - r2));
		// What the mirror shows: the view bounced off the surface.
		vec3 refl = reflect(vec3(0.0, 0.0, -1.0), n);
		vec3 light = normalize(vec3(light_origin.x * 2.0 - 1.0, -(light_origin.y * 2.0 - 1.0), 0.6));
		float sky = refl.y - horizon;
		if (sky > 0.45) {
			col = colors[1];
		} else if (sky > 0.1 || (sky > 0.0 && dith)) {
			col = colors[2];
		} else if (sky > -0.12) {
			col = colors[3];
		} else {
			col = colors[4];
		}
		// Stars in the reflection, sharp points in a few directions.
		vec3 cell = floor(refl * 14.0);
		if (sky > 0.0 && hash3(cell) < stars * 0.15 && length(fract(refl * 14.0) - 0.5) < 0.18) {
			col = colors[6];
		}
		// The highlight: the light seen in the mirror.
		float spec = dot(refl, light);
		if (spec > shine || (spec > shine - 0.03 && dith)) {
			col = colors[0];
		}
		// Panel seams on the turning surface.
		float c = cos(rotation);
		float s = sin(rotation);
		vec3 m = vec3(n.x * c - n.y * s, n.x * s + n.y * c, n.z);
		float lon = atan(m.x, m.z) + t;
		float lat = asin(clamp(m.y, -1.0, 1.0));
		float ns = floor(seams);
		if (ns > 0.0) {
			vec2 g = vec2(lon / TAU * ns * 2.0, lat / PI * ns);
			vec2 f = abs(fract(g) - 0.5);
			float w = 0.06 / max(m.z, 0.25);
			if ((f.x > 0.5 - w || f.y > 0.5 - w) && col != colors[0]) {
				col = colors[5];
			}
		}
		// The rim catches the light's colour.
		if (r2 > 0.9 && dot(normalize(p), normalize(light.xy * vec2(1.0, -1.0))) > 0.3 && dith) {
			col = colors[1];
		}
	}
	COLOR = col;
}
