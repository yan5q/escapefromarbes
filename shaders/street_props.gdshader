shader_type spatial;
// School front, parked cars, paving: vertex colours (sRGB), one draw call each.
// Same fake night light as osm_facade so they sit in the backdrop, but still
// lit, so the flashlight and the street lamps work on them.
// COLOR.a < 0.5 = glows (lit window).
render_mode diffuse_lambert, cull_back;

uniform float foot_y = -2.77;
uniform float gloss = 0.1;
uniform vec3 ambient = vec3(0.07, 0.078, 0.1);
uniform vec3 moon_dir = vec3(0.45, 0.75, 0.35);
uniform vec3 moon_col = vec3(0.06, 0.068, 0.09);
uniform vec3 lamp_col = vec3(0.3, 0.18, 0.085);
uniform float lamp_height = 15.0;

varying float v_up;

void vertex() {
	v_up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - foot_y;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 0.2 + gloss * 0.5;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 light = ambient + moon_col * max(dot(wn, normalize(moon_dir)), 0.0);
	light += lamp_col * (1.0 - smoothstep(0.0, lamp_height, v_up)) * (1.0 - 0.6 * max(-wn.y, 0.0));
	EMISSION = COLOR.a < 0.5 ? c * 1.3 : c * light;
}
