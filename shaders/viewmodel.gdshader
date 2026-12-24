shader_type spatial;

// Low-poly first-person items + hand, and the same models in hotbar icons.
// Lit per pixel by the real scene lights (flashlight included), with a rim
// and a small fill so the hand never goes pitch black.
// depth_hack > 0 squeezes depth into the nearest slice of the (reversed-Z)
// depth range: the viewmodel never clips into walls, but keeps its own
// internal ordering.
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.7;
uniform float metallic : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.4;
uniform float rim : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
// Fraction of albedo always emitted (set by the ViewModel from scene light).
uniform float fill = 0.05;
uniform float depth_hack : hint_range(0.0, 1.0, 1.0) = 0.0;

void vertex() {
	vec4 p = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (depth_hack > 0.5) {
		// Reversed-Z: 1 = near plane. Map [0,1] -> [0.94,1].
		p.z = p.w * (0.94 + 0.06 * clamp(p.z / p.w, 0.0, 1.0));
	}
	POSITION = p;
}

void fragment() {
	vec3 col = albedo_color.rgb * COLOR.rgb;
	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	RIM = rim;
	RIM_TINT = 0.5;
	EMISSION = col * fill + emission_color.rgb * emission_energy;
}
