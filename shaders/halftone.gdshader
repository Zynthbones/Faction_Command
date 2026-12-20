// Flat colour with halftone shading: darker faces get bigger accent dots (no solid shading).
// dot_points picks the dot shape and shows the piece's offense:
// -1 none (board tiles), 0 tiny points, 1 dot (diamond), 2 short line, 3 triangle, 4+ star with that many points.
// Wounded pieces show jagged cracks; through them a grid of large cubes drifts past.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 base_color : source_color = vec3(0.94);
uniform vec3 dot_color : source_color = vec3(0.0, 0.94, 1.0);
uniform int dot_points = 1;
uniform float dot_spacing = 7.0;
uniform float dot_scale = 1.0;

// Wounded cracks.
uniform mat4 part_xform = mat4(1.0);     // this part's transform inside the piece
uniform bool wounded = false;
uniform vec3 crack_color : source_color = vec3(0.0);   // the opposite team colour
uniform float crack_seed = 0.0;
uniform float cube_size = 0.12;
uniform float drift_speed = 0.12;

varying vec3 piece_pos;
varying vec3 piece_normal;

// World-space direction toward the light. The board sets it every frame from the light that
// casts the shadows, so dot shading sits on the side away from the light, with the shadows.
global uniform vec3 piece_light_dir;

void vertex() {
	piece_pos = (part_xform * vec4(VERTEX, 1.0)).xyz;
	piece_normal = normalize((part_xform * vec4(NORMAL, 0.0)).xyz);
}

float shape(vec2 p, int n) {
	float d = length(p);
	float a = atan(p.y, p.x) + 1.5707963;
	if (n == 1) {
		return abs(p.x) + abs(p.y) - 0.75;
	} else if (n == 2) {
		vec2 q = vec2(p.x * 0.7071 - p.y * 0.7071, p.x * 0.7071 + p.y * 0.7071);
		return max(abs(q.x) - 0.22, abs(q.y) - 0.95);
	} else if (n == 3) {
		float k = 6.2831853 / 3.0;
		float ang = mod(a, k) - k * 0.5;
		return d * cos(ang) - 0.5;
	}
	float k = 6.2831853 / float(n);
	float t = abs(mod(a, k) - k * 0.5) / (k * 0.5);   // 1 at a tip, 0 in a valley
	float r = mix(0.42, 1.0, t);
	return d - r;
}

float hash(float x) {
	return fract(sin(x * 127.1 + crack_seed * 311.7) * 43758.5453);
}

// Chipped-glass web: thin straight spokes from an impact point, joined by broken polygon rings.
// Works in a 2D projection of piece space (front/back faces use x,y; side faces use z,y).
// Returns a distance-like value; the caller turns it into a ~1px line with fwidth.
float web_dist(vec2 p, vec2 c) {
	vec2 d = p - c;
	float r = length(d);
	if (r > 0.36) {
		return 1.0;
	}
	const int SPOKES = 7;
	float a = atan(d.y, d.x) + 3.14159265;           // 0..2pi
	float best = 1.0;
	// Spokes at jittered angles; each stops at its own random length.
	float prev_a = 0.0;
	for (int i = 0; i < SPOKES; i++) {
		float ai = (float(i) + 0.15 + 0.7 * hash(float(i))) * 6.2831853 / float(SPOKES);
		float len = 0.16 + 0.2 * hash(float(i) + 40.0);
		vec2 dir = vec2(cos(ai - 3.14159265), sin(ai - 3.14159265));
		float along = dot(d, dir);
		if (along > 0.0 && along < len) {
			best = min(best, abs(dir.x * d.y - dir.y * d.x));
		}
	}
	// Rings: in each wedge between two spokes, a straight segment at a few radii, some left out.
	float wedge = 6.2831853 / float(SPOKES);
	int k = int(floor(a / wedge));
	float mid = (float(k) + 0.5) * wedge;
	float half_w = wedge * 0.5;
	float poly_r = r * cos(a - mid) / cos(half_w);     // straight chord between the spokes
	for (int j = 0; j < 3; j++) {
		float rr = 0.05 + float(j) * 0.07 + 0.02 * hash(float(k * 3 + j) + 70.0);
		if (hash(float(k * 3 + j) + 90.0) < 0.35) {
			continue;   // broken ring
		}
		best = min(best, abs(poly_r - rr));
	}
	return best;
}

// 1 on a crack line, 0 elsewhere.
float crack_line(vec3 p, vec3 n) {
	if (abs(n.y) > 0.8 || p.y < 0.12) {
		return 0.0;   // keep tops and the base clean
	}
	vec2 q = abs(n.z) > abs(n.x) ? p.xy : p.zy;
	vec2 c = vec2((hash(5.0) - 0.5) * 0.2, 0.45 + hash(6.0) * 0.2);
	float d = web_dist(q, c);
	float px = max(fwidth(d), 0.0005);
	return 1.0 - smoothstep(0.6 * px, 1.4 * px, d);
}

void fragment() {
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float lit = clamp(dot(world_n, normalize(piece_light_dir)), 0.0, 1.0);
	float dark = 1.0 - lit;
	vec3 col = base_color;
	if (dot_points >= 0 && dark > 0.3) {
		vec2 cell = FRAGCOORD.xy / dot_spacing;
		vec2 f = fract(cell) - 0.5;
		float r = (dark - 0.2) * 0.62 * dot_scale;
		int n = dot_points;
		if (n == 0) {
			// 0 offense: tiny points that barely grow with shade.
			n = 1;
			r = 0.16 + (dark - 0.3) * 0.08;
		}
		if (shape(f / max(r, 0.001), n) < 0.0) {
			col = dot_color;
		}
	}
	if (wounded && crack_line(piece_pos, piece_normal) > 0.5) {
		vec3 q = floor((piece_pos + vec3(TIME * drift_speed, TIME * drift_speed * 0.6, 0.0)) / cube_size);
		col = mod(q.x + q.y + q.z, 2.0) < 1.0 ? dot_color : crack_color;
	}
	ALBEDO = col;
}
