shader_type spatial;
// Unshaded on purpose: the city is backdrop and the in-game lights + shadow
// maps cost ~2 ms/frame on it. Lighting is faked (ambient + moon + a warm
// street-lamp band low on street-facing walls).
render_mode unshaded, cull_disabled;

// Low-poly city facades: one material for every OSM building wall. Windows are
// drawn procedurally (no geometry): UV = (metres along this wall, metres up),
// UV2 = (building seed, wall length). Vertex COLOR = stucco tint.
// Roofs use the same shader with UV2.y < 0 (flat colour, no windows).

uniform float storey = 4.0;
uniform float bay = 3.2;
uniform float lit_ratio = 0.2;
uniform float ground_shop = 1.0;
uniform float detail = 1.0;   // 0 = far LOD (no sills / cornice)
uniform vec3 ambient : source_color = vec3(0.115, 0.125, 0.165);
uniform vec3 moon_dir = vec3(0.45, 0.75, 0.35);
uniform vec3 moon_col : source_color = vec3(0.125, 0.138, 0.195);
uniform vec3 lamp_col : source_color = vec3(0.42, 0.27, 0.13);

varying vec3 v_world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float seed = UV2.x;
	float wall_len = UV2.y;
	if (wall_len < 0.0) {
		// Roof: rows of tiles, snow lying on the flat parts and in patches on slopes.
		float up = clamp(dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0, 1.0);
		float row = v_world.y * 3.2;
		float tile = 0.72 + 0.28 * step(0.25, fract(row)) - 0.18 * hash(vec2(floor(row), floor((v_world.x + v_world.z) * 1.6)));
		float patchy = step(0.62, hash(floor(v_world.xz * 0.55) + floor(v_world.y * 0.9) * 7.0));
		vec3 c = mix(COLOR.rgb * mix(1.0, tile, detail), vec3(0.62, 0.65, 0.7), max(smoothstep(0.85, 0.97, up) * 0.6, patchy * 0.3 * step(0.2, up)));
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		ALBEDO = c * (ambient * 2.0 + moon_col * 2.0 * max(dot(wn, normalize(moon_dir)), 0.0) + lamp_col * 0.12);
	} else {
		vec2 uv = UV;
		float cols = max(1.0, floor(wall_len / bay));
		float cw = wall_len / cols;
		float col = floor(uv.x / cw);
		float fx = fract(uv.x / cw);
		float fl = floor(uv.y / storey);
		float fy = fract(uv.y / storey);
		vec3 stucco = COLOR.rgb;
		// Soot / grime toward the pavement, slight per-storey variation.
		stucco *= mix(0.72, 1.0, smoothstep(0.0, 4.0, uv.y));
		stucco *= 0.94 + 0.06 * hash(vec2(seed, fl));
		vec3 c = stucco;
		float emit = 0.0;
		vec3 emit_col = vec3(0.0);
		bool is_ground = fl < 0.5;
		bool street = COLOR.a > 0.5;
		// Window rectangle inside each bay (+ frame band around the glass).
		float wx = abs(fx - 0.5);
		float half_w = 0.2;
		float y_lo = 0.28;
		float y_hi = 0.78;
		if (is_ground) {
			if (street && ground_shop > 0.5) {
				half_w = 0.36; y_lo = 0.1; y_hi = 0.72;   // shop front
			} else {
				half_w = 0.16; y_lo = 0.42; y_hi = 0.78;  // small rear / cellar-ish
			}
		}
		float fr = 0.035;  // frame thickness (fraction of bay / storey)
		bool in_frame = wx < half_w + fr && fy > y_lo - fr && fy < y_hi + fr;
		bool win = wx < half_w && fy > y_lo && fy < y_hi;
		if (wall_len < 2.2) {
			win = false;
			in_frame = false;
		}
		float gy = (fy - y_lo) / (y_hi - y_lo);
		float gx = (fx - 0.5) / half_w;
		// Glazing bars: a cross, like old box windows.
		bool bars = win && (abs(gx) < 0.06 || abs(gy - 0.62) < 0.035);
		if (win && !bars) {
			float h = hash(vec2(seed * 13.1 + col, fl * 7.7));
			if (h < lit_ratio) {
				vec3 warm = mix(vec3(1.0, 0.68, 0.34), vec3(1.0, 0.86, 0.62), hash(vec2(col, seed)));
				if (h < lit_ratio * 0.18) {
					warm = vec3(0.45, 0.6, 1.0); // TV glow
				}
				emit_col = warm * (0.75 + 0.25 * gy);
				emit = 1.0;
				c = warm * 0.3;
			} else if (h < lit_ratio + 0.12) {
				// Drawn curtains catching street light.
				c = vec3(0.32, 0.27, 0.2) * (0.8 + 0.2 * sin(fx * 60.0));
				emit_col = vec3(0.05, 0.035, 0.02);
				emit = 1.0;
			} else {
				// Dark glass with a cold sky reflection toward the top.
				c = mix(vec3(0.03, 0.035, 0.05), vec3(0.12, 0.15, 0.22), gy * gy);
			}
		} else if (in_frame || bars) {
			c = vec3(0.78, 0.76, 0.7) * 0.75;   // painted timber frame
		} else if (detail > 0.5) {
			// Sill under each window, cornice line at the top of each storey.
			if (wx < half_w + 0.05 && fy > y_lo - 0.07 && fy < y_lo - fr && !is_ground) {
				c = stucco * 1.2;
			}
			if (fy > 0.96) {
				c = stucco * 0.8;
			}
			// Plinth band along the ground floor.
			if (uv.y < 0.6) {
				c = stucco * 0.6;
			}
		}
		// Faint fill so facades read against the night sky even out of lamp reach.
		emit_col += stucco * 0.012 * (1.0 - emit);
		emit = 1.0;
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 light = ambient + moon_col * max(dot(wn, normalize(moon_dir)), 0.0);
		if (street) {
			// A lamp every 26 m: pools of light climbing the wall, dark between.
			float pool = 0.5 + 0.5 * cos((uv.x + seed * 26.0) * 6.2832 / 26.0);
			light += lamp_col * (0.5 + 1.8 * pool * pool) * (1.0 - smoothstep(0.0, 6.0 + 5.0 * pool, uv.y));
		}
		ALBEDO = c * light + emit_col * 1.6;
	}
}
