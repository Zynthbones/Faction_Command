// Slowly moving background: grey halftone dots swell and shrink in slow straight diagonal bands
// ("halftone tide"). Now and then a band of light sweeps across and tints the dots it passes
// in one player's accent, alternating between the two players.
shader_type canvas_item;

uniform vec3 bg : source_color = vec3(0.14, 0.14, 0.15);
uniform vec3 dot_grey : source_color = vec3(0.22, 0.22, 0.23);
uniform vec3 accent_a : source_color = vec3(0.0, 0.94, 1.0);
uniform vec3 accent_b : source_color = vec3(1.0, 0.1, 0.8);
uniform float cell = 14.0;          // dot spacing in pixels
uniform float sweep_period = 11.0;  // seconds between possible sweeps
uniform float t_offset = 0.0;       // for screenshots

float hash(float x) { return fract(sin(x * 91.17) * 43758.5453); }

void fragment() {
	float t = TIME + t_offset;
	vec2 px = FRAGCOORD.xy;
	// Two slow bands made of straight ramps (triangle waves), multiplied for a criss-cross tide.
	float b1 = abs(fract(dot(px, vec2(0.0018, 0.0011)) - t * 0.02) - 0.5) * 2.0;
	float b2 = abs(fract(dot(px, vec2(-0.0009, 0.0016)) + t * 0.013) - 0.5) * 2.0;
	float s = clamp(b1 * b2 * 1.2 - 0.1, 0.0, 0.8);
	// Occasional sweep: a straight band crossing the screen over ~4 seconds.
	float n = floor(t / sweep_period);
	float phase = fract(t / sweep_period) * sweep_period / 4.0;      // 0..1 during the sweep
	vec2 uv = px * SCREEN_PIXEL_SIZE;
	float u = uv.x * 0.75 + (1.0 - uv.y) * 0.25;
	float glow = 0.0;
	if (phase < 1.0 && hash(n) > 0.25) {
		float pos = mix(-0.3, 1.3, phase);
		glow = 1.0 - clamp(abs(u - pos) / 0.12, 0.0, 1.0);    // straight ramp, no curve
	}
	vec3 accent = mod(n, 2.0) < 1.0 ? accent_a : accent_b;
	s = max(s, glow * 0.55);
	vec2 f = fract(px / cell) - 0.5;
	vec3 col = bg;
	if (abs(f.x) + abs(f.y) < s * 0.5) {
		col = mix(dot_grey, accent * 0.75, step(0.15, glow));
	}
	COLOR = vec4(col, 1.0);
}
