shader_type sky;
// Stars (a panorama picture), Prague's light on the haze, and the city's skyline
// as a strip round the horizon (tools/make_skyline.py; its TOP and BOT).

uniform sampler2D stars : source_color, filter_linear;
uniform sampler2D skyline : source_color, filter_linear, repeat_enable;
uniform vec3 city_glow : source_color = vec3(0.6, 0.41, 0.31);
const float TOP = 20.0;
const float BOT = -6.0;

void sky() {
	float el = degrees(asin(clamp(EYEDIR.y, -1.0, 1.0)));
	float glow = exp(-max(el, 0.0) / 3.6);
	vec3 c = textureLod(stars, SKY_COORDS, 0.0).rgb * (1.0 - 0.6 * glow) + city_glow * glow;
	if (el < TOP) {
		vec4 s = textureLod(skyline, vec2(SKY_COORDS.x, clamp((TOP - el) / (TOP - BOT), 0.001, 0.999)), 0.0);
		c = mix(c, s.rgb, s.a);
	}
	// Below the rooftops there is nothing to see.
	COLOR = c * clamp(1.0 + (el + 1.5) / 4.0, 0.0, 1.0);
}
