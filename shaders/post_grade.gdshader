shader_type canvas_item;

// Post pass on the game viewport (never on UI): colour grade, vignette,
// film grain, subtle chromatic aberration. Clean image — no CRT, no pixelation.

uniform float aberration : hint_range(0.0, 0.01, 0.0001) = 0.0018;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float vignette_radius : hint_range(0.1, 1.5, 0.01) = 0.78;
uniform float grain_amount : hint_range(0.0, 0.2, 0.001) = 0.025;
uniform float grain_size : hint_range(0.5, 4.0, 0.1) = 1.6;

// Split toning: cold teal shadows, warm sodium highlights.
uniform vec3 shadow_tint : source_color = vec3(0.8, 0.95, 1.14);
uniform vec3 highlight_tint : source_color = vec3(1.08, 1.0, 0.88);
uniform float split_balance : hint_range(-1.0, 1.0, 0.01) = 0.0;
uniform float contrast : hint_range(0.5, 1.6, 0.01) = 1.14;
uniform float saturation : hint_range(0.0, 2.0, 0.01) = 0.92;
uniform float black_lift : hint_range(0.0, 0.1, 0.001) = 0.008;
uniform float grading_amount : hint_range(0.0, 1.0, 0.01) = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);

	// Chromatic aberration grows towards the frame edges.
	vec2 off = c * aberration * (0.4 + r2 * 4.0);
	vec3 col;
	col.r = texture(TEXTURE, uv + off).r;
	col.g = texture(TEXTURE, uv).g;
	col.b = texture(TEXTURE, uv - off).b;

	// Grade (input is already tonemapped, display-referred).
	vec3 ungraded = col;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float t = smoothstep(0.0, 1.0, luma + split_balance * 0.25);
	col *= mix(shadow_tint, highlight_tint, t);
	col = (col - 0.5) * contrast + 0.5;
	luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);
	col = col * (1.0 - black_lift) + black_lift * vec3(0.55, 0.65, 0.8);
	col = mix(ungraded, col, grading_amount);
	luma = dot(col, vec3(0.2126, 0.7152, 0.0722));

	// Vignette.
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 vc = c * vec2(1.0, aspect);
	float v = smoothstep(vignette_radius, vignette_radius - 0.55, length(vc) * 1.35);
	col *= mix(1.0 - vignette_strength, 1.0, v);

	// Animated film grain, stronger in the shadows (like real film).
	vec2 gp = floor(FRAGCOORD.xy / grain_size);
	float n = hash(gp + fract(TIME * 7.13) * 91.7) - 0.5;
	col += n * grain_amount * (1.2 - luma);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
