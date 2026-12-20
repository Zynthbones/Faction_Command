shader_type canvas_item;
// Drop-shadow border for UI boxes and cards: a checker of two colours drifting slowly,
// like the grid seen through a wounded piece's cracks. Cells are in screen pixels so the
// pattern lines up across every box on screen.

uniform vec4 col_a : source_color = vec4(0.0, 0.94, 1.0, 1.0);
uniform vec4 col_b : source_color = vec4(0.93, 0.92, 0.9, 1.0);
uniform float cell = 5.0;          // pixels
uniform float drift_speed = 9.0;   // pixels per second
uniform float shimmer = 0.0;       // 1: special cards, a bright band sweeps across now and then

void fragment() {
	vec2 q = floor((FRAGCOORD.xy + vec2(TIME * drift_speed, TIME * drift_speed * 0.6)) / cell);
	vec3 c = mod(q.x + q.y, 2.0) < 1.0 ? col_a.rgb : col_b.rgb;
	// Shimmer: a straight diagonal band crossing the screen about every 6 seconds.
	float u = FRAGCOORD.x + FRAGCOORD.y * 0.5;
	float pos = mod(TIME * 420.0, 2800.0) - 300.0;
	float band = 1.0 - clamp(abs(u - pos) / 70.0, 0.0, 1.0);
	c = mix(c, vec3(1.0), band * shimmer * 0.9);
	COLOR = vec4(c, COLOR.a);
}
