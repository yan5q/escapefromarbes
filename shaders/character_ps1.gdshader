shader_type spatial;

// Black silhouettes by default; set use_texture=1 for scanned/textured characters.
render_mode unshaded, specular_disabled, cull_back, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
uniform float use_texture : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform float snap_resolution : hint_range(80.0, 720.0, 1.0) = 280.0;
uniform float vertex_jitter : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shade_wrap : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float grade_dark : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float grade_desat : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec4 grade_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float grade_strength : hint_range(0.0, 1.0, 0.01) = 0.0;

void fragment() {
	vec3 col = albedo_color.rgb;
	if (use_texture > 0.5) {
		col = texture(albedo_texture, UV).rgb * albedo_color.rgb;
	}
	ALBEDO = col * tint.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
