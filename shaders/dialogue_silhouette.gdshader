shader_type canvas_item;

// Knock out near-white backgrounds; keep black silhouette for dialogue portraits.

uniform vec4 tint : source_color = vec4(0.82, 0.76, 0.64, 1.0);
uniform float soft_edge : hint_range(0.0, 0.2) = 0.08;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float luma = max(c.r, max(c.g, c.b));
	float a = (1.0 - smoothstep(1.0 - soft_edge - 0.12, 1.0 - soft_edge, luma)) * c.a;
	// Keep dark pixels; fade whites to transparent.
	float ink = 1.0 - smoothstep(0.05, 0.55, luma);
	COLOR = vec4(tint.rgb, a * ink * tint.a);
}
