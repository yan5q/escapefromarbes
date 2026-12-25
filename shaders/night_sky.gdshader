shader_type sky;
// Cheap night sky: dark gradient, hashed star field, a hazy moon and a faint
// orange city glow at the horizon (Prague never gets fully dark).

uniform vec3 zenith : source_color = vec3(0.008, 0.01, 0.025);
uniform vec3 horizon : source_color = vec3(0.045, 0.05, 0.08);
uniform vec3 city_glow : source_color = vec3(0.16, 0.09, 0.05);
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.84);
uniform float star_density = 0.0015;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, -0.2, 1.0);
	vec3 c = mix(horizon, zenith, smoothstep(0.0, 0.55, h));
	c += city_glow * pow(1.0 - clamp(h, 0.0, 1.0), 10.0) * 0.6;
	if (d.y > 0.02) {
		vec3 cell = floor(d * 260.0);
		float r = hash(cell);
		if (r < star_density * 10.0) {
			float tw = 0.6 + 0.4 * fract(r * 977.0);
			vec3 cp = (cell + 0.5) / 260.0;
			float k = smoothstep(0.0028, 0.0, length(d - normalize(cp)));
			c += vec3(0.85, 0.88, 1.0) * k * tw * smoothstep(0.02, 0.2, d.y) * (0.5 + r * 60.0);
		}
	}
	vec3 m = normalize(moon_dir);
	float md = dot(d, m);
	c += vec3(0.75, 0.78, 0.85) * smoothstep(0.9994, 0.9997, md);
	c += vec3(0.08, 0.09, 0.12) * pow(max(md, 0.0), 300.0);
	COLOR = c;
}
