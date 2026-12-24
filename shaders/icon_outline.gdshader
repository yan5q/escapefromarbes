shader_type canvas_item;

// 1-texel dark outline around a pixel-art icon (transparent background).
uniform vec4 outline_color : source_color = vec4(0.02, 0.02, 0.03, 0.95);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float a = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		COLOR = a > 0.5 ? outline_color : vec4(0.0);
	} else {
		COLOR = vec4(c.rgb, 1.0);
	}
}
