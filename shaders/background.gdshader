// Slowly moving menu/game background. Greys only, straight lines, halftone dots; a faint accent touch.
shader_type canvas_item;

uniform int mode = 0;          // 0 halftone tide, 1 paper folds, 2 cube grid, 3 drifting shards
uniform vec3 accent : source_color = vec3(0.0, 0.94, 1.0);
uniform vec3 bg : source_color = vec3(0.14, 0.14, 0.15);
uniform float speed = 1.0;
uniform float t_offset = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Halftone diamond dot of size s (0..1) in a cell grid of `cell` px.
float dotmask(vec2 px, float cell, float s) {
	vec2 f = fract(px / cell) - 0.5;
	return step(abs(f.x) + abs(f.y), s * 0.5);
}

void fragment() {
	float t = (TIME + t_offset) * speed;
	vec2 px = FRAGCOORD.xy;
	vec3 col = bg;
	if (mode == 0) {
		// Halftone tide: dot size follows slow straight bands sweeping across.
		float w = dot(px, vec2(0.0018, 0.0011)) - t * 0.02;
		float band = abs(fract(w) - 0.5) * 2.0;             // triangle wave: straight ramps
		float band2 = abs(fract(dot(px, vec2(-0.0009, 0.0016)) + t * 0.013) - 0.5) * 2.0;
		float s = clamp(band * band2 * 1.2 - 0.1, 0.0, 0.8);
		col = mix(col, vec3(0.22), dotmask(px, 14.0, s));
	} else if (mode == 1) {
		// Paper folds: big flat triangle facets on a slowly sliding lattice, shaded with dots.
		vec2 p = px / 260.0 + vec2(t * 0.01, t * 0.004);
		vec2 g = floor(p);
		vec2 f = fract(p);
		float upper = step(f.x, f.y);
		vec2 id = g * 2.0 + upper;
		float shade = hash(id + floor(t * 0.02 + hash(id) * 4.0) * 0.0);
		shade = 0.5 + 0.5 * sin(t * 0.05 + hash(id) * 6.28);
		col = mix(col, vec3(0.2), dotmask(px, 9.0, shade * 0.7));
		float edge = min(min(f.x, f.y), min(1.0 - f.x, 1.0 - f.y));
		edge = min(edge, abs(f.x - f.y) * 0.7071);
		col = mix(col, vec3(0.26), step(edge * 260.0, 1.0));
	} else if (mode == 2) {
		// Isometric cube grid drifting; tops get dots, one cube edge now and then glints in the accent.
		vec2 p = px / 70.0 + vec2(t * 0.03, t * 0.015);
		vec2 q = vec2(p.x * 0.57735 * 2.0, p.y + p.x * 0.57735);
		vec2 c = floor(q);
		vec2 f = fract(q);
		float face = f.x > f.y ? 0.0 : 1.0;
		float d = min(min(f.x, f.y), min(1.0 - f.x, 1.0 - f.y));
		d = min(d, abs(f.x - f.y) * 0.7071);
		if (face < 0.5) {
			col = mix(col, vec3(0.2), dotmask(px, 8.0, 0.45));
		}
		float glint = step(0.985, hash(c + floor(t * 0.25)));
		col = mix(col, mix(vec3(0.27), accent * 0.8, glint), step(d * 70.0, 1.2));
	} else {
		// Drifting shards: sparse outlined triangles rising slowly.
		vec2 p = px / 150.0 + vec2(0.0, -t * 0.04);
		vec2 c = floor(p);
		vec2 f = fract(p) - 0.5;
		float h = hash(c);
		if (h > 0.55) {
			float a = h * 40.0 + t * 0.1 * (h - 0.75);
			mat2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
			vec2 q = r * f;
			float sz = 0.12 + 0.18 * hash(c + 7.0);
			// Equilateral triangle distance.
			float k = sqrt(3.0);
			vec2 u = q / sz;
			u.x = abs(u.x) - 1.0;
			u.y = u.y + 1.0 / k;
			if (u.x + k * u.y > 0.0) u = vec2(u.x - k * u.y, -k * u.x - u.y) / 2.0;
			u.x -= clamp(u.x, -2.0, 0.0);
			float dist = -length(u) * sign(u.y) * sz;
			float line = step(abs(dist) * 150.0, 1.2);
			vec3 lc = hash(c + 3.0) > 0.85 ? accent * 0.7 : vec3(0.3);
			col = mix(col, lc, line);
			if (dist > 0.0) {
				col = mix(col, vec3(0.2), dotmask(px, 8.0, 0.35));
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
