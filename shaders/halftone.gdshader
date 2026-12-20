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
uniform float cube_size = 0.22;
uniform float drift_speed = 0.12;

varying vec3 piece_pos;
varying vec3 piece_normal;

const vec3 LIGHT_DIR = vec3(-0.45, 0.65, 0.62);   // view space, from upper left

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

// Zigzag made of straight segments: value at x of a line through random points every `step`.
float zigzag(float x, float step, float amp, float salt) {
	float i = floor(x / step);
	float f = fract(x / step);
	float a = (hash(i + salt) - 0.5) * amp;
	float b = (hash(i + 1.0 + salt) - 0.5) * amp;
	return mix(a, b, f);
}

// 1 inside a crack. Cracks live in piece space so they stay put as the piece moves.
float crack_mask(vec3 p, vec3 n) {
	if (abs(n.y) > 0.8) {
		return 0.0;   // flat tops and bottoms: a band there would fill the whole face
	}
	float around = atan(p.z, p.x) * 0.35;           // roughly arc length on a slim piece
	float w = 0.036;
	// A crack running around the piece.
	float y1 = 0.42 + hash(3.0) * 0.25 + zigzag(around, 0.12, 0.14, 10.0);
	float m = step(abs(p.y - y1), w);
	// A crack running down from it.
	float x0 = (hash(5.0) - 0.5) * 0.6;
	float x1 = x0 + zigzag(p.y, 0.1, 0.12, 20.0);
	float side = p.x * 0.7 + p.z * 0.7;
	m = max(m, step(abs(side - x1), w * 0.9) * step(p.y, y1) * step(0.12, p.y));
	// A short branch going up.
	float x2 = -x0 * 0.6 + zigzag(p.y, 0.07, 0.16, 30.0);
	float side2 = p.x * 0.7 - p.z * 0.7;
	m = max(m, step(abs(side2 - x2), w * 0.8) * step(y1, p.y) * step(p.y, y1 + 0.3));
	return m;
}

void fragment() {
	float lit = clamp(dot(normalize(NORMAL), normalize(LIGHT_DIR)), 0.0, 1.0);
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
	if (wounded && piece_pos.y > 0.1 && crack_mask(piece_pos, piece_normal) > 0.5) {
		vec3 q = floor((piece_pos + vec3(TIME * drift_speed, TIME * drift_speed * 0.6, 0.0)) / cube_size);
		col = mod(q.x + q.y + q.z, 2.0) < 1.0 ? dot_color : crack_color;
	}
	ALBEDO = col;
}
