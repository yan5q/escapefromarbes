shader_type spatial;
// Laid over a quest item (material_overlay): a slow amber breath, strongest at the edges.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

void vertex() {
	// A hair towards the eye: the PSX materials snap their vertices, so depths never match.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 0.985;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float breath = 0.6 + 0.4 * sin(TIME * 2.6);
	ALBEDO = vec3(1.0, 0.62, 0.24) * (0.03 + 0.28 * rim) * breath;
}
