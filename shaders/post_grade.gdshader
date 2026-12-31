shader_type canvas_item;

// Post pass on the game viewport (never on UI): colour grade, vignette,
// film grain, chromatic aberration, and a worn VHS tape over all of it.

// 0 = clean image, 1 = home video from the nineties.
uniform float vhs : hint_range(0.0, 1.5, 0.05) = 1.0;
// Tape damage for scares, 0..1; StoryDirector drives it.
uniform float glitch : hint_range(0.0, 1.0, 0.01) = 0.0;
// Cigarette smoke in your eyes, 0..1; Sablik drives it.
uniform float smoke : hint_range(0.0, 1.0, 0.01) = 0.0;
const float LINES = 800.0;

uniform float aberration : hint_range(0.0, 0.01, 0.0001) = 0.0018;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float vignette_radius : hint_range(0.1, 1.5, 0.01) = 0.78;
uniform float grain_amount : hint_range(0.0, 0.2, 0.001) = 0.025;
uniform float grain_size : hint_range(0.5, 4.0, 0.1) = 1.6;

// Split toning: cold teal shadows, warm sodium highlights.
uniform vec3 shadow_tint : source_color = vec3(0.8, 1.0, 1.06);
uniform vec3 highlight_tint : source_color = vec3(1.07, 1.0, 0.86);
uniform float split_balance : hint_range(-1.0, 1.0, 0.01) = 0.0;
uniform float contrast : hint_range(0.5, 1.6, 0.01) = 1.14;
uniform float saturation : hint_range(0.0, 2.0, 0.01) = 0.74;
uniform float black_lift : hint_range(0.0, 0.1, 0.001) = 0.008;
uniform float grading_amount : hint_range(0.0, 1.0, 0.01) = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

const mat3 TO_YIQ = mat3(vec3(0.299, 0.596, 0.211), vec3(0.587, -0.274, -0.523), vec3(0.114, -0.322, 0.312));
const mat3 TO_RGB = mat3(vec3(1.0, 1.0, 1.0), vec3(0.956, -0.272, -1.106), vec3(0.621, -0.647, 1.703));

void fragment() {
	vec2 uv = UV;
	vec2 clean_uv = uv;
	float on = min(vhs, 1.0);
	float field = floor(TIME * 25.0);            // the tape runs at 25 fields a second
	float line = floor(uv.y * LINES);
	if (vhs > 0.0) {
		uv.y = mix(uv.y, (line + 0.5) / LINES, on);
		// Lines never quite start at the same place; a crease rolls by now and then.
		float wob = (hash(vec2(line * 0.013, field * 0.017)) - 0.5) * 0.0003;
		wob += sin(uv.y * 9.0 + TIME * 1.3) * 0.0002;
		float roll = fract(TIME * 0.061);
		float crease = smoothstep(0.018, 0.0, abs(uv.y - roll)) * step(0.8, hash(vec2(floor(TIME * 0.061), 3.1)));
		wob += crease * (hash(vec2(line * 0.031, field)) - 0.3) * 0.005;
		// Head switching: the last few lines are always torn.
		float foot = smoothstep(0.993, 1.0, uv.y);
		wob += foot * (0.006 + 0.01 * hash(vec2(line * 0.07, field)));
		wob += glitch * (hash(vec2(floor(uv.y * 26.0) * 0.37, field)) - 0.5) * 0.09;
		uv.x += wob * vhs;
	}
	uv = (uv - 0.5) * (0.994 + 0.005 * sin(TIME * 0.43)) + 0.5;     // the room breathes, barely
	uv += smoke * 0.014 * vec2(sin(uv.y * 8.0 + TIME * 1.9) + 0.5 * sin(uv.y * 19.0 - TIME * 2.7), cos(uv.x * 7.0 + TIME * 1.6));
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);

	// Chromatic aberration grows towards the frame edges.
	vec2 off = c * aberration * (0.4 + r2 * 4.0);
	vec3 col;
	col.r = texture(TEXTURE, uv + off).r;
	col.g = texture(TEXTURE, uv).g;
	col.b = texture(TEXTURE, uv - off).b;
	if (smoke > 0.0) {      // watering eyes: everything twice, behind a grey haze that drifts
		vec2 two = vec2(0.016 * smoke * (1.0 + 0.5 * sin(TIME * 1.1)), 0.004 * smoke);
		col = mix(col, 0.5 * (texture(TEXTURE, uv + two).rgb + texture(TEXTURE, uv - two).rgb), min(smoke * 1.5, 0.8));
		float haze = 0.6 + 0.2 * sin(uv.x * 5.0 + TIME * 0.7 + 2.0 * sin(uv.y * 3.0 - TIME * 0.4)) + 0.2 * sin(uv.y * 6.0 + TIME * 0.5);
		col = mix(col, vec3(0.2, 0.2, 0.19), smoke * 0.55 * haze);
	}

	if (vhs > 0.0) {
		// Luma a little soft, colour much softer and dragged to the right.
		float px = 1.0 / 900.0;
		vec3 lum = col * 0.5 + texture(TEXTURE, uv + vec2(px * 0.8, 0.0)).rgb * 0.25 + texture(TEXTURE, uv - vec2(px * 0.8, 0.0)).rgb * 0.25;
		vec3 chroma = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			chroma += texture(TEXTURE, uv - vec2(px * (float(i) * 1.3 - 2.0) * (1.0 + glitch * 5.0), 0.0)).rgb;
		}
		vec3 yiq = TO_YIQ * lum;
		// Recorders sharpen: a faint bright edge right of dark things.
		yiq.x += (yiq.x - (TO_YIQ * texture(TEXTURE, uv - vec2(px * 3.0, 0.0)).rgb).x) * 0.12;
		yiq.yz = (TO_YIQ * (chroma / 6.0)).yz * 0.88;
		yiq.x = yiq.x * 0.94 + 0.03;             // blacks are never black on tape
		col = mix(col, TO_RGB * yiq, on);
	}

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

	if (vhs > 0.0) {
		float row = hash(vec2(line * 0.0171, field * 0.031));
		float dash = hash(vec2(floor(clean_uv.x * 90.0 + row * 50.0) * 0.013, line * 0.019 + field * 0.007));
		float tape = hash(vec2(floor(clean_uv.x * 640.0) * 0.0037, line * 0.0053) + field * 0.0131) - 0.5;
		col += tape * vhs * (0.1 + glitch * 0.15) * (1.15 - luma);
		col += step(0.99994 - glitch * 0.01, dash) * 0.22 * vhs;                 // dropouts
		float torn = smoothstep(0.993, 1.0, clean_uv.y);
		col = mix(col, vec3(0.32 + tape * 0.5), torn * 0.2 * on);
		col *= 1.0 - 0.035 * on * mod(line + field, 2.0);                         // interlacing
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
