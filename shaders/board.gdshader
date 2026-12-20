// Board tiles. Lit only so they can catch shadows: a shadow shows as grey halftone dots,
// never as solid shading (visual rule 3). The light itself adds no brightness.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform vec3 base_color : source_color = vec3(0.93);
uniform float shadow_dim = 0.55;   // how dark a shadow dot is, as a share of the tile colour
uniform float dot_spacing = 7.0;

void fragment() {
	ALBEDO = base_color;
}

void light() {
	float shade = clamp(1.0 - ATTENUATION, 0.0, 1.0);
	float k = 1.0;
	if (shade > 0.1) {
		vec2 f = fract(FRAGCOORD.xy / dot_spacing) - 0.5;
		if (abs(f.x) + abs(f.y) < shade * 0.42) {
			k = shadow_dim;
		}
	}
	DIFFUSE_LIGHT = vec3(k);
}
