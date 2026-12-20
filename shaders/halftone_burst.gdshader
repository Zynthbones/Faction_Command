// Accent halftone burst for the winning kill and the win screen: diamond dots (like the
// background) that swell where a ring passes, then settle to `fill` behind it.
// No solid shading: everything is dots on transparent (or on `bg` when bg_alpha > 0).
shader_type canvas_item;

uniform vec3 accent : source_color = vec3(0.0, 0.94, 1.0);
uniform vec4 bg : source_color = vec4(0.06, 0.06, 0.07, 0.0);
uniform vec2 origin = vec2(960.0, 540.0);   // screen pixels
uniform float radius = 0.0;                 // ring position in pixels
uniform float ring = 140.0;                 // ring width in pixels
uniform float fill = 0.0;                   // dot size left behind the ring (0..1)
uniform float fade = 1.0;                   // overall strength
uniform float cell = 16.0;                  // dot spacing in pixels

void fragment() {
	vec2 px = FRAGCOORD.xy;
	vec2 cellc = (floor(px / cell) + 0.5) * cell;   // one size per dot so edges stay crisp
	float d = distance(cellc, origin);
	// Straight ramps only: full size at the ring, falling off linearly on both sides.
	float at_ring = 1.0 - clamp(abs(d - radius) / ring, 0.0, 1.0);
	float behind = d < radius ? fill : 0.0;
	float s = max(at_ring, behind) * fade;
	vec2 f = fract(px / cell) - 0.5;
	if (abs(f.x) + abs(f.y) < s * 0.5) {
		COLOR = vec4(accent, 1.0);
	} else {
		COLOR = bg;
	}
}
