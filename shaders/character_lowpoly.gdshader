shader_type spatial;

// Low-poly characters with modern lighting: per-pixel diffuse, soft spec,
// rim light so silhouettes read against dark rooms, crisp nearest textures.
// Used by CharacterLook for the photo-based NPCs.
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, hint_default_white;
uniform float use_texture : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform float use_vertex_color : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float snap_resolution : hint_range(80.0, 720.0, 1.0) = 260.0;
uniform float vertex_jitter : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.75;
uniform float rim : hint_range(0.0, 1.0, 0.01) = 0.35;
// Keeps characters faintly readable in unlit rooms (fraction of albedo emitted).
uniform float ambient_lift : hint_range(0.0, 1.0, 0.01) = 0.03;

void vertex() {
	vec4 clip_position = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (vertex_jitter > 0.001 && abs(clip_position.w) > 0.0001) {
		float snap = mix(720.0, snap_resolution, vertex_jitter);
		vec4 snapped = clip_position;
		snapped.xy = floor(clip_position.xy / clip_position.w * snap + 0.5) / snap * clip_position.w;
		POSITION = snapped;
	} else {
		POSITION = clip_position;
	}
}

void fragment() {
	vec3 col = albedo_color.rgb;
	if (use_texture > 0.5) {
		col *= texture(albedo_texture, UV).rgb;
	}
	if (use_vertex_color > 0.5) {
		col *= COLOR.rgb;
	}
	col *= tint.rgb;
	ALBEDO = col;
	EMISSION = col * ambient_lift;
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
	METALLIC = 0.0;
	RIM = rim;
	RIM_TINT = 0.6;
}
