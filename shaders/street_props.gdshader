shader_type spatial;
// School front, parked cars, paving: vertex colours (sRGB), one draw call each.
// Same fake night light as osm_facade so they sit in the backdrop, but still
// lit, so the flashlight and the street lamps work on them. A world-space
// plaster grain (the house's exterior texture) keeps big flat faces from
// looking like plastic.
// COLOR.a < 0.5 = glows (lit window).
render_mode diffuse_lambert, cull_back;

uniform float foot_y = -2.77;
uniform float gloss = 0.1;
uniform vec3 ambient = vec3(0.022, 0.025, 0.034);
uniform vec3 moon_dir = vec3(0.45, 0.75, 0.35);
uniform vec3 moon_col = vec3(0.022, 0.026, 0.038);
uniform vec3 lamp_col = vec3(0.1, 0.062, 0.03);
uniform float lamp_height = 15.0;
// How strongly real lights (moon, bulbs, flashlight) light the colours.
uniform float lit = 0.26;
// Night washes the colour out: blend towards a cool grey of the same value.
uniform float desat = 0.55;
uniform sampler2D grain_texture : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float grain = 0.0;
uniform float grain_scale = 0.22;   // repeats per metre

varying float v_up;
varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_up = w_pos.y - foot_y;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (grain > 0.001 && COLOR.a >= 0.5) {
		vec3 an = abs(w_nrm);
		vec2 uv = an.y > 0.6 ? w_pos.xz : (an.x > an.z ? w_pos.zy : w_pos.xy);
		float g = dot(texture(grain_texture, uv * grain_scale).rgb, vec3(0.299, 0.587, 0.114));
		float g2 = dot(texture(grain_texture, uv * grain_scale * 0.31 + 0.17).rgb, vec3(0.299, 0.587, 0.114));
		// Mean of the texture is ~0.84: centre the grain on 1, deepen it a bit.
		float k = clamp((g * 0.7 + g2 * 0.3) / 0.84, 0.0, 1.3);
		c *= mix(1.0, k * k, grain);
	}
	if (COLOR.a >= 0.5) {
		float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = mix(c, lum * vec3(0.9, 0.96, 1.12), desat);
	}
	ALBEDO = c * lit;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 0.2 + gloss * 0.5;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 light = ambient + moon_col * max(dot(wn, normalize(moon_dir)), 0.0);
	light += lamp_col * (1.0 - smoothstep(0.0, lamp_height, v_up)) * (1.0 - 0.6 * max(-wn.y, 0.0));
	EMISSION = COLOR.a < 0.5 ? c * 1.1 : c * light;
}
