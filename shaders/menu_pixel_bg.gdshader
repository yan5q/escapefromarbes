shader_type canvas_item;

// Main-menu backdrop: the courtyard photo crushed to chunky pixels with an
// ordered (Bayer) dither and a small night palette, plus falling pixel snow.

uniform float px = 4.0;            // screen pixels per art pixel
uniform float levels = 8.0;        // colour steps per channel
uniform float drift = 0.0;         // slow pan, driven from script
uniform float zoom = 1.0;          // slow push-in (slideshow), driven from script
uniform vec2 pan = vec2(0.0);      // slow drift direction (slideshow)
uniform float fade = 1.0;          // layer opacity for crossfades
uniform float snow_amt = 1.0;      // pixel snow only on outdoor shots
uniform float exposure = 1.0;      // per-slide brightness

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[y * 4 + x]) / 16.0 - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 tex_px = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 cell = floor(FRAGCOORD.xy / px);
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	// Sample the photo at the centre of each art pixel (cover-fit + pan).
	vec2 suv = (cell * px + px * 0.5) / res;
	float aspect_s = res.x / res.y;
	float aspect_t = tex_px.x / tex_px.y;
	vec2 uv = suv;
	if (aspect_t > aspect_s) {
		uv.x = (uv.x - 0.5) * aspect_s / aspect_t + 0.5;
	} else {
		uv.y = (uv.y - 0.5) * aspect_t / aspect_s + 0.5;
	}
	uv = (uv - 0.5) * 0.92 / zoom + 0.5 + vec2(drift, 0.0) + pan;
	vec3 c = texture(TEXTURE, uv).rgb * exposure;
	// Night grade: lift blues, crush blacks, keep warm windows warm.
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 cold = vec3(0.16, 0.2, 0.32) * l * 1.4;
	vec3 warm = c * vec3(1.15, 0.92, 0.6);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	c = mix(cold, warm, max(smoothstep(0.45, 0.75, l), smoothstep(0.22, 0.45, sat)));
	c = pow(c, vec3(0.95)) * 1.45;
	// Ordered dither + posterize.
	c += bayer4(cell) * 0.7 / levels;
	c = floor(c * levels + 0.5) / levels;
	// Pixel snow: three layers of 1-art-pixel flakes.
	float snow = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float speed = 6.0 + fi * 5.0;
		vec2 g = cell + vec2(sin(TIME * 0.4 + fi + cell.y * 0.05) * (1.0 + fi), TIME * speed);
		vec2 gc = floor(g / (9.0 - fi * 2.0));
		vec2 gl = mod(g, 9.0 - fi * 2.0);
		float h = hash(gc + fi * 17.0);
		if (snow_amt > 0.5 && h > 0.9 && gl.x < 1.0 && gl.y < 1.0) {
			snow = max(snow, 0.45 + fi * 0.25);
		}
	}
	c = mix(c, vec3(0.86, 0.9, 0.98), snow);
	// Vignette, stepped.
	float v = distance(suv, vec2(0.5));
	c *= 1.0 - floor(smoothstep(0.35, 0.85, v) * 4.0) / 6.0;
	COLOR = vec4(c, fade);
}
