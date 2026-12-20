shader_type canvas_item;
render_mode blend_mix;
// Space station: a spinning wheel with spokes, a central hub with a blinking
// beacon and long solar panels, seen at a tilt. The wheel turns once per loop
// (time 0 -> 2*PI with time_speed 1). Fills its frame (wheel radius 0.46).

uniform float pixels : hint_range(10, 600) = 100.0;
uniform float rotation : hint_range(0.0, 6.28) = 0.2;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed : hint_range(0.0, 2.0, 1.0) = 1.0;
uniform bool should_dither = true;
uniform float flatten : hint_range(0.2, 1.0) = 0.45;
uniform float rim_width : hint_range(0.03, 0.15) = 0.07;
uniform float spokes : hint_range(2.0, 8.0, 1.0) = 4.0;
uniform float windows : hint_range(0.0, 1.0) = 0.5;
uniform float panels : hint_range(0.0, 1.0) = 1.0;
// 0-2: hull light -> dark, 3: windows, 4: beacon, 5: solar panels
uniform vec4 colors[6] : source_color;
uniform float seed : hint_range(1, 100) = 1.0;
uniform float time = 0.0;

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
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
	vec2 q = vec2(p.x, p.y / flatten); // into the wheel's plane
	float r = length(q);
	float ang = atan(q.y, q.x);
	vec2 light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	float R = 0.46;
	vec4 col = vec4(0.0);
	vec4 far_rim = vec4(0.0);
	vec4 near_rim = vec4(0.0);

	// The rim: a tube round the wheel, segmented, with lit windows.
	if (r > R - rim_width && r < R) {
		float k = (r - (R - rim_width)) / rim_width; // 0 inner edge, 1 outer edge
		float seg = fract((ang - t) / TAU * 24.0);
		float lit = dot(normalize(q), -light);
		vec4 hull = k > 0.65 ? (lit > 0.2 ? colors[0] : colors[1]) : (k > 0.25 ? colors[1] : colors[2]);
		if (seg < 0.08) {
			hull = colors[2];
		}
		float cell = floor((ang - t) / TAU * 24.0 * 3.0);
		if (k > 0.3 && k < 0.6 && hash(mod(cell, 72.0)) < windows && fract((ang - t) / TAU * 72.0) < 0.5) {
			hull = colors[3];
		}
		if (q.y < 0.0) {
			far_rim = hull;
		} else {
			near_rim = hull;
		}
	}
	col = far_rim;
	// Solar panels along the axis (up and down from the hub).
	if (panels > 0.5 && abs(p.x) < 0.07 && abs(p.y) > 0.07 && abs(p.y) < 0.36) {
		float stripe = fract(abs(p.y) * 30.0);
		col = stripe < 0.15 ? colors[2] : colors[5];
		if (abs(p.x) > 0.06) {
			col = colors[1];
		}
	}
	// Spokes from hub to rim, turning with the wheel.
	float ns = floor(spokes);
	float spoke = abs(fract((ang - t) / TAU * ns + 0.5) - 0.5) * TAU / ns * r;
	if (r > 0.08 && r < R - rim_width && spoke < 0.012) {
		col = q.y < 0.0 ? colors[2] : colors[1];
	}
	// Hub and beacon.
	if (length(p) < 0.08) {
		col = length(p - light * 0.03) < 0.05 ? colors[0] : colors[1];
	}
	if (length(p) < 0.025 && sin(t * 4.0) > 0.3) {
		col = colors[4];
	}
	if (near_rim.a > 0.0) {
		col = near_rim;
	}
	COLOR = col;
}
