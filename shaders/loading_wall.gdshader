shader_type canvas_item;

// Loading screen wall: chunky pixel-art lobby tiles (3 px pixels) under a
// warm pool of light from above, fading to black at the edges.

uniform float px = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = floor(FRAGCOORD.xy / px);
	vec2 tile = floor(p / 16.0);
	vec2 in_t = mod(p, 16.0);
	float grout = (in_t.x < 1.0 || in_t.y < 1.0) ? 1.0 : 0.0;
	float n = hash(tile) * 0.06 + hash(p) * 0.025;
	vec3 base = vec3(0.11, 0.12, 0.105) + n;
	// Bevel: lit top-left edge of each tile.
	if (in_t.y == 1.0 || in_t.x == 1.0) base += 0.025;
	vec3 col = mix(base, vec3(0.035, 0.035, 0.04), grout);
	// Light pool centred above the clock, quantised to bands (pixel-art style).
	vec2 uv = (p * px) / res;
	float d = distance(uv * vec2(res.x / res.y, 1.0), vec2(0.5 * res.x / res.y, 0.18));
	float light = 1.0 - smoothstep(0.1, 0.95, d);
	light = floor(light * 6.0) / 6.0;
	col *= 0.25 + light * 1.1;
	col *= vec3(1.08, 1.0, 0.86);
	COLOR = vec4(col, 1.0);
}
