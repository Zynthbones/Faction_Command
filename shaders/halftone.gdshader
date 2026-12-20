// Flat colour with halftone shading: darker faces get bigger accent dots (no solid shading).
// dot_points picks the dot shape and shows the piece's offense:
// 0 none, 1 dot (diamond), 2 short line, 3 triangle, 4+ star with that many points.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 base_color : source_color = vec3(0.94);
uniform vec3 dot_color : source_color = vec3(0.0, 0.94, 1.0);
uniform int dot_points = 1;
uniform float dot_spacing = 7.0;
uniform float dot_scale = 1.0;

const vec3 LIGHT_DIR = vec3(-0.45, 0.65, 0.62);   // view space, from upper left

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

void fragment() {
	float lit = clamp(dot(normalize(NORMAL), normalize(LIGHT_DIR)), 0.0, 1.0);
	float dark = 1.0 - lit;
	vec3 col = base_color;
	if (dot_points > 0 && dark > 0.3) {
		vec2 cell = FRAGCOORD.xy / dot_spacing;
		vec2 f = fract(cell) - 0.5;
		float r = (dark - 0.2) * 0.62 * dot_scale;
		if (shape(f / max(r, 0.001), dot_points) < 0.0) {
			col = dot_color;
		}
	}
	ALBEDO = col;
}
