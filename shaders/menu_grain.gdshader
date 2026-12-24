shader_type canvas_item;

// Soft animated film grain for the main menu.

uniform float strength : hint_range(0.0, 0.35) = 0.12;
uniform float speed : hint_range(0.0, 8.0) = 2.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float n = hash(floor(uv * vec2(640.0, 360.0) + t));
	n = mix(n, hash(floor(uv * vec2(220.0, 140.0) - t * 0.7)), 0.45);
	float grain = (n - 0.5) * 2.0 * strength;
	COLOR = vec4(vec3(0.5 + grain), strength * 0.85);
}
