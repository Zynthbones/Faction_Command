// Slowly moving background: grey halftone dots whose size follows drifting 2D value noise
// ("halftone tide"). Now and then a band of light sweeps across and tints the dots it passes
// in one player's accent: player 1's sweeps travel left to right, player 2's right to left.
shader_type canvas_item;

uniform vec3 bg : source_color = vec3(0.14, 0.14, 0.15);
uniform vec3 dot_grey : source_color = vec3(0.22, 0.22, 0.23);
uniform vec3 accent_a : source_color = vec3(0.0, 0.94, 1.0);
uniform vec3 accent_b : source_color = vec3(1.0, 0.1, 0.8);
uniform float cell = 14.0;          // dot spacing in pixels
uniform float sweep_period = 33.0;  // seconds between possible sweeps
uniform float sweep_time = 12.0;    // seconds a sweep takes to cross
uniform float t_offset = 0.0;       // for screenshots

float hash(float x) { return fract(sin(x * 91.17) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Value noise: random values on a grid, blended across each cell.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float t = TIME + t_offset;
	vec2 px = FRAGCOORD.xy;
	// Dot size from two layers of value noise drifting in different directions.
	vec2 cellc = (floor(px / cell) + 0.5) * cell;    // one noise value per dot, so dots stay crisp
	float nz = noise(cellc / 340.0 + vec2(t * 0.012, t * 0.005)) * 0.65
		+ noise(cellc / 150.0 - vec2(t * 0.007, -t * 0.011)) * 0.35;
	float s = clamp((nz - 0.38) * 1.9, 0.0, 0.8);
	// Occasional sweep: a straight band crossing the screen over ~4 seconds.
	float n = floor(t / sweep_period);
	float phase = fract(t / sweep_period) * sweep_period / sweep_time;   // 0..1 during the sweep
	vec2 uv = px * SCREEN_PIXEL_SIZE;
	float u = uv.x * 0.75 + (1.0 - uv.y) * 0.25;
	float glow = 0.0;
	if (phase < 1.0 && hash(n) > 0.25) {
		float pos = mod(n, 2.0) < 1.0 ? mix(-0.3, 1.3, phase) : mix(1.3, -0.3, phase);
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
