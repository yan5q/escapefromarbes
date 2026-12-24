shader_type spatial;

// World surfaces: low-poly geometry + crisp (nearest, mip-mapped) textures, but
// modern lighting — per-pixel light, specular for SSR, derivative bump mapping
// (no tangents needed) and world-space grime so big walls don't look flat.
// vertex_jitter > 0 brings back the PS1 vertex snap (off by default).

render_mode diffuse_burley, cull_back, depth_draw_opaque;

uniform vec4 albedo_color : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap_anisotropic, hint_default_white;
// Same texture, smooth-filtered — only used as a height field for bump.
uniform sampler2D height_texture : filter_linear_mipmap, hint_default_white;
uniform float use_texture : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float snap_resolution : hint_range(80.0, 720.0, 1.0) = 240.0;
uniform float vertex_jitter : hint_range(0.0, 1.0, 0.01) = 0.0;

uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float bump_strength : hint_range(0.0, 8.0, 0.01) = 1.2;
// Large-scale dirt / damp variation in world space.
uniform sampler2D grime_texture : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float grime_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float grime_scale = 0.35;
// Texture splatting. Layer A: a second material blended in through a tileable
// world-space mask with a height-aware edge (brick under plaster, cobbles...).
// Layer B: snow, only on up-facing surfaces. Both are mapped in world space so
// merged (batched) meshes and arbitrary UVs don't matter.
uniform sampler2D splat_mask : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D splat_texture : source_color, filter_nearest_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float splat_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float splat_scale = 0.5;       // texture repeats per metre
uniform float splat_mask_scale = 0.06; // mask repeats per metre
uniform float splat_roughness : hint_range(0.0, 1.0, 0.01) = 0.9;
uniform float splat_up_only : hint_range(0.0, 1.0, 1.0) = 0.0; // 1 = floors only
uniform sampler2D snow_texture : source_color, filter_nearest_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float snow_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float snow_scale = 0.6;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float self_fill : hint_range(0.0, 1.0, 0.01) = 0.0; // fake ambient lift (exterior stucco)

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Writing POSITION anywhere means it must be written on every path.
	vec4 clip_position = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (vertex_jitter > 0.001 && abs(clip_position.w) > 0.0001) {
		float snap = mix(720.0, snap_resolution, vertex_jitter);
		clip_position.xy = floor(clip_position.xy / clip_position.w * snap + 0.5) / snap * clip_position.w;
	}
	POSITION = clip_position;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_texture, uv);
	vec3 albedo = mix(albedo_color.rgb, tex.rgb * albedo_color.rgb, use_texture);

	if (alpha_scissor > 0.001 && use_texture > 0.5 && tex.a < alpha_scissor) {
		discard;
	}

	if (grime_amount > 0.001) {
		// Triplanar-ish: pick the plane facing the surface normal.
		vec3 an = abs(world_nrm);
		vec2 g_uv = an.y > 0.6 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
		float g = texture(grime_texture, g_uv * grime_scale).r;
		float g2 = texture(grime_texture, g_uv * grime_scale * 3.7 + 0.31).r;
		float dirt = smoothstep(0.35, 0.85, g * 0.7 + g2 * 0.3);
		// Walls get darker towards the floor (scuffs) — floors stay even.
		float low = an.y < 0.6 ? (1.0 - smoothstep(0.0, 0.9, fract(world_pos.y / 4.8 + 0.001) * 4.8)) : 0.0;
		albedo *= 1.0 - grime_amount * (dirt * 0.16 + low * 0.08);
	}

	float rough = roughness;
	float bump_k = 1.0;
	if (splat_amount > 0.001 || snow_amount > 0.001) {
		vec3 an = abs(world_nrm);
		vec2 w_uv = an.y > 0.6 ? world_pos.xz : (an.x > an.z ? world_pos.zy : world_pos.xy);
		float m = texture(splat_mask, w_uv * splat_mask_scale).r;
		float m2 = texture(splat_mask, w_uv * splat_mask_scale * 4.3 + 0.37).r;
		float field = m * 0.8 + m2 * 0.2;
		float base_h = dot(albedo, vec3(0.333));
		if (splat_amount > 0.001) {
			vec3 st = texture(splat_texture, w_uv * splat_scale * vec2(1.0, an.y > 0.6 ? 1.0 : -1.0)).rgb;
			// Height-blend: the layer's own luminance pushes the edge around, so
			// patches break along mortar lines / stones instead of a soft smear.
			float h = dot(st, vec3(0.333));
			float t = field + (h - base_h) * 0.25 - (1.0 - splat_amount);
			float w = smoothstep(0.0, 0.04, t);
			w *= mix(1.0, step(0.6, world_nrm.y), splat_up_only);
			albedo = mix(albedo, st, w);
			rough = mix(rough, splat_roughness, w);
			bump_k *= 1.0 - w;
		}
		if (snow_amount > 0.001) {
			float up = smoothstep(0.55, 0.85, world_nrm.y);
			vec3 sn = texture(snow_texture, w_uv * snow_scale).rgb;
			// snow_amount ~ fraction of up-facing area covered.
			float t = field - (1.0 - snow_amount);
			float w = smoothstep(0.0, 0.05, t) * up;
			albedo = mix(albedo, sn, w);
			rough = mix(rough, 0.55, w);
			bump_k *= 1.0 - w;
		}
	}

	if (use_texture > 0.5 && bump_strength * bump_k > 0.001) {
		float h = dot(texture(height_texture, uv).rgb, vec3(0.299, 0.587, 0.114));
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhdx = dFdx(h);
		float dhdy = dFdy(h);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
		NORMAL = normalize(abs(det) * NORMAL - bump_strength * bump_k * 0.02 * grad);
	}

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = specular;
	METALLIC = 0.0;
	EMISSION = emission_color.rgb * emission_energy + albedo * self_fill;
}
