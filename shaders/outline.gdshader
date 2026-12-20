// Inverted-hull border in pure black or white. Dotted for created pieces.
shader_type spatial;
render_mode unshaded, cull_front;

uniform vec3 color : source_color = vec3(0.0);
uniform float width = 0.022;
uniform bool dotted = false;

void vertex() {
	vec3 dir = length(VERTEX) > 0.0001 ? normalize(VERTEX) : NORMAL;
	VERTEX += dir * width;
}

void fragment() {
	if (dotted && mod(floor(FRAGCOORD.x / 4.0) + floor(FRAGCOORD.y / 4.0), 2.0) < 1.0) {
		discard;
	}
	ALBEDO = color;
}
