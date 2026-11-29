// The ground of a stage: soil, grass, flowers, water, ponds, chasms, plazas.
// It runs on the GPU from small per-cell data textures, drawn flat (one pixel
// per world pixel) and projected onto the island's top face.
shader_type canvas_item;
render_mode blend_disabled;

// Per cell (linear filtering gives smooth blends): R green, G lush, B meadow, A water.
uniform sampler2D cells : filter_linear, repeat_disable;
uniform vec2 grid = vec2(24.0, 24.0);
uniform int seed = 1;
// 0 marshes, 1 plains, 2 desert, 3 mountains.
uniform int biome = 1;
uniform float time_s = 0.0;
// Sites: geom is (cx, cy, rx, ry) in pixels, or a rect (x0, y0, x1, y1) for
// waterfalls and the Tigris. info is (kind, progress, alive, extra).
uniform int site_count = 0;
uniform vec4 site_geom[12];
uniform vec4 site_info[12];

const float POND = 0.0;
const float GROVE = 1.0;
const float MEADOW = 2.0;
const float BASIN = 4.0;
const float MARSH = 5.0;
const float FALL = 6.0;
const float TEMPLE = 7.0;
const float SHRINE = 8.0;
const float TIGRIS = 9.0;

// Palette (DawnBringer 32).
const vec3 C_s = vec3(0.851, 0.627, 0.400);
const vec3 C_S = vec3(0.933, 0.765, 0.604);
const vec3 C_B = vec3(0.561, 0.337, 0.231);
const vec3 C_b = vec3(0.400, 0.224, 0.192);
const vec3 C_K = vec3(0.271, 0.157, 0.235);
const vec3 C_G = vec3(0.416, 0.745, 0.188);
const vec3 C_g = vec3(0.600, 0.898, 0.314);
const vec3 C_D = vec3(0.216, 0.580, 0.431);
const vec3 C_d = vec3(0.294, 0.412, 0.184);
const vec3 C_W = vec3(0.388, 0.608, 1.000);
const vec3 C_w = vec3(0.373, 0.804, 0.894);
const vec3 C_l = vec3(0.357, 0.431, 0.882);
const vec3 C_f = vec3(0.796, 0.859, 0.988);
const vec3 C_R = vec3(0.518, 0.494, 0.529);
const vec3 C_r = vec3(0.608, 0.678, 0.718);
const vec3 C_e = vec3(0.541, 0.435, 0.188);
const vec3 C_E = vec3(0.322, 0.294, 0.141);
const vec3 C_x = vec3(0.412, 0.416, 0.416);
const vec3 SAND_DARK = vec3(0.804, 0.580, 0.361);
const vec3 WET_SOIL = vec3(0.659, 0.431, 0.271);

float hashf(int x, int y, int s) {
	uint h = (uint(x) * 374761393u) ^ (uint(y) * 668265263u) ^ (uint(s) * 2246822519u);
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h) / 4294967295.0;
}

float smooth3(float t) { return t * t * (3.0 - 2.0 * t); }

float value_noise(vec2 p, int s) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float tx = smooth3(f.x);
	float ty = smooth3(f.y);
	int ix = int(i.x);
	int iy = int(i.y);
	float a = hashf(ix, iy, s);
	float b = hashf(ix + 1, iy, s);
	float c = hashf(ix, iy + 1, s);
	float d = hashf(ix + 1, iy + 1, s);
	return mix(mix(a, b, tx), mix(c, d, tx), ty);
}

float fbm(vec2 p, int s, int octaves) {
	float sum = 0.0;
	float amp = 1.0;
	float freq = 1.0;
	float norm = 0.0;
	for (int o = 0; o < octaves; o++) {
		sum += amp * value_noise(p * freq, s + o * 1013);
		norm += amp;
		amp *= 0.5;
		freq *= 2.0;
	}
	return sum / norm;
}

// Dry ground colours of each region: base, light, dark, crack, crack width.
void palette(out vec3 base, out vec3 light, out vec3 dark, out vec3 crack, out float width) {
	if (biome == 0) {
		base = mix(C_s, C_e, 0.45); light = mix(C_s, C_e, 0.25); dark = mix(C_s, C_e, 0.65); crack = C_b; width = 0.02;
	} else if (biome == 2) {
		base = mix(C_s, C_S, 0.45); light = mix(C_s, C_S, 0.8); dark = mix(C_s, C_S, 0.15); crack = C_s; width = 0.0;
	} else if (biome == 3) {
		base = mix(C_s, C_R, 0.55); light = mix(C_S, C_r, 0.55); dark = mix(C_B, C_x, 0.55); crack = C_x; width = 0.014;
	} else {
		base = C_s; light = mix(C_s, C_S, 0.6); dark = SAND_DARK; crack = C_B; width = 0.011;
	}
}

vec3 dry_at(int px, int py, float h) {
	vec2 f = vec2(float(px), float(py));
	vec3 base; vec3 light; vec3 dark; vec3 crack_c; float width;
	palette(base, light, dark, crack_c, width);
	float blot = fbm(f * 0.035, seed + 12, 3);
	vec3 col = base;
	if (blot > 0.64 || (blot > 0.61 && h < 0.5)) col = light;
	else if (blot < 0.34 || (blot < 0.37 && h < 0.5)) col = dark;
	float crack = value_noise(f * 0.09, seed + 13);
	if (abs(crack - 0.5) < width && blot <= 0.6 && blot >= 0.4) col = mix(col, crack_c, 0.7);
	if (biome == 2) {
		// Wind ripples across the dunes.
		float ripple = sin((f.x * 0.55 + f.y * 0.28) + blot * 14.0);
		if (ripple > 0.93) col = mix(col, C_S, 0.6);
		else if (ripple < -0.96) col = mix(col, C_s, 0.5);
	}
	if (h < 0.004) col = C_R;
	else if (h < 0.012) col = C_e;
	return col;
}

vec3 flower_col(float hb) {
	int k = int(hb * 997.0) % 5;
	if (k == 0) return vec3(0.984, 0.949, 0.212);
	if (k == 1) return vec3(1.0);
	if (k == 2) return vec3(0.843, 0.482, 0.729);
	if (k == 3) return vec3(0.851, 0.341, 0.388);
	return C_l;
}

// Flowers are little 5-pixel crosses on a 4×4 grid. Returns alpha 0 for none.
vec4 flower(int px, int py, float density) {
	int bx = px / 4;
	int by = py / 4;
	float hb = hashf(bx, by, seed + 77);
	if (hb >= density) return vec4(0.0);
	int dx = px - (bx * 4 + 2);
	int dy = py - (by * 4 + 2);
	if (dx == 0 && dy == 0) return vec4(C_S, 1.0);
	if (abs(dx) + abs(dy) == 1) return vec4(flower_col(hb), 1.0);
	return vec4(0.0);
}

// Brush-stroke grass tufts: a few blades on a 4×4 grid, lit on top, shaded at the root.
vec3 tuft(int px, int py, float h, vec3 base) {
	int bx = px / 4;
	int by = py / 4;
	float hb = hashf(bx, by, seed + 59);
	if (hb < 0.3) {
		int lx = px % 4;
		int ly = py % 4;
		if (hb < 0.15) lx = 3 - lx;
		if ((lx == 1 && ly == 2) || (lx == 2 && ly == 1) || (lx == 3 && ly == 0)) return C_g;
		if ((lx == 2 && ly == 2) || (lx == 3 && ly == 1)) return mix(base, C_D, 0.7);
	}
	float up = py > 0 ? hashf(px, py - 1, seed + 3) : 1.0;
	if (h < 0.03) return C_g;
	if (up < 0.03) return C_D;
	return base;
}

void fragment() {
	vec2 size = grid * 16.0;
	int px = int(floor(UV.x * size.x));
	int py = int(floor(UV.y * size.y));
	vec2 pf = vec2(float(px) + 0.5, float(py) + 0.5);
	vec4 cell = texture(cells, pf / size);
	float na = fbm(vec2(float(px), float(py)) * 0.09, seed + 10, 2) - 0.5;
	float nb = value_noise(vec2(float(px), float(py)) * 0.25, seed + 11) - 0.5;
	float h = hashf(px, py, seed + 3);
	vec3 col = vec3(0.0);
	bool has = false;

	// Waterfalls: a dark chasm at the valley's edge; water pours in as it fills.
	for (int k = 0; k < site_count; k++) {
		vec4 g = site_geom[k];
		vec4 info = site_info[k];
		if (info.x != FALL) continue;
		float x0 = g.x; float y0 = g.y; float x1 = g.z; float y1 = g.w; float p = info.y;
		bool right = info.w > 0.5;
		float wob = na * 3.0;
		bool inside = right
			? (pf.x > x0 + wob && pf.x < x1 && pf.y > y0 + wob * 0.5 && pf.y < y1 - wob * 0.5)
			: (pf.y > y0 + wob && pf.y < y1 && pf.x > x0 + wob * 0.5 && pf.x < x1 - wob * 0.5);
		if (inside) {
			float depth = clamp(right ? (pf.x - x0) / (x1 - x0) : (pf.y - y0) / (y1 - y0), 0.0, 1.0);
			bool pour = p > 0.0 && (right ? pf.y < y0 + (y1 - y0) * min(p * 1.2, 1.0) : pf.x < x0 + (x1 - x0) * min(p * 1.2, 1.0));
			if (pour) {
				float streak = (sin(pf.x * 1.7 + h * 3.0) * 0.5 + 0.5) * 0.6 + sin((pf.y - time_s * 45.0) * 0.35 + pf.x) * 0.4;
				col = streak > 0.75 ? C_f : (streak > 0.35 ? C_w : C_W);
			} else {
				col = depth > 0.55 ? C_K : mix(C_b, C_K, depth * 1.8);
			}
			has = true;
		}
	}

	// The Tigris bed: a wavy bank; the water runs in from the left as it fills.
	for (int k = 0; k < site_count; k++) {
		if (site_info[k].x != TIGRIS) continue;
		vec4 g = site_geom[k];
		float p = site_info[k].y;
		float bank = g.w - 4.0 + (na - 0.5) * 6.0;
		if (pf.x >= g.x && pf.x < g.z && pf.y >= g.y && pf.y < bank) {
			bool wet = pf.x < g.x + (g.z - g.x) * (p * 1.1);
			if (wet) {
				col = pf.y > bank - 2.0 ? C_w : (h < 0.06 ? C_f : (na > 0.55 ? C_W : C_l));
			} else if (abs(pf.y - bank) < 2.0 || h < 0.04) {
				col = mix(C_B, C_b, 0.4);
			} else {
				vec3 b; vec3 l; vec3 d; vec3 c; float w;
				palette(b, l, d, c, w);
				col = mix(d, C_B, 0.35);
			}
			has = true;
		}
	}

	// Paved ground under the temple, the shrine and the puzzle steles.
	if (!has) {
		for (int k = 0; k < site_count; k++) {
			float kind = site_info[k].x;
			if (!(kind == TEMPLE || kind == SHRINE || kind >= 100.0)) continue;
			vec4 g = site_geom[k];
			vec2 r = g.zw + 3.0;
			vec2 d = (pf - g.xy) / r;
			if (max(abs(d.x), abs(d.y)) + na * 0.06 < 1.0) {
				int tx = int(pf.x - g.x + 64.0);
				int ty = int(pf.y - g.y + 64.0);
				bool joint = tx % 8 == 0 || ty % 8 == 0 || ((ty / 8) % 2 == 0 && (tx + 4) % 8 == 0);
				bool sand = kind == TEMPLE;
				vec3 a = sand ? C_S : C_r;
				vec3 b = sand ? C_s : C_R;
				vec3 base = h < 0.5 ? a : mix(a, b, 0.35);
				col = joint ? mix(base, C_B, 0.45) : base;
				has = true;
				break;
			}
		}
	}

	// Ponds, basins and the reed marsh.
	for (int k = 0; k < site_count; k++) {
		float kind = site_info[k].x;
		if (!(kind == POND || kind == BASIN || kind == MARSH)) continue;
		vec4 g = site_geom[k];
		vec2 r = kind == BASIN ? vec2(12.0, 11.0) : (kind == MARSH ? g.zw + vec2(4.0, 3.0) : g.zw + 1.0);
		float p = site_info[k].y;
		bool alive = site_info[k].z > 0.5;
		vec2 d = (pf - g.xy) / r;
		float e = length(d) + na * 0.12;
		if (e < 1.0) {
			float rr = p * 0.95;
			if (kind == MARSH && e < rr && nb > 0.3) {
				// Reed beds: low green islands between the channels.
				col = nb > 0.38 ? C_d : mix(C_d, C_G, 0.5);
			} else if (e < rr - 0.1) {
				bool sparkle = h < 0.04 && sin(time_s * 2.5 + h * 500.0) > 0.92;
				col = sparkle ? vec3(1.0) : (e < rr * 0.5 ? C_l : C_W);
			} else if (e < rr) {
				col = C_w;
			} else {
				// Cracked mud, darker as water approaches.
				float crack = abs(nb) < 0.03 ? 1.0 : 0.0;
				vec3 m = mix(C_B, C_b, clamp(p * 1.5 + crack, 0.0, 1.0));
				col = kind == BASIN ? mix(m, C_b, 0.4) : m;
			}
			has = true;
			break;
		} else if (e < 1.13 && kind == POND) {
			col = alive ? C_S : C_B;
			has = true;
			break;
		}
	}

	// Streams.
	if (!has) {
		float wv = cell.a + nb * 0.18;
		if (wv > 0.5) {
			float band = sin(float(px + py) * 0.22 - time_s * 2.0 + nb * 4.0);
			bool twinkle = h < 0.04 && sin(time_s * 2.5 + h * 500.0) > 0.92;
			col = twinkle ? vec3(1.0) : (wv < 0.57 ? C_w : ((band > 0.95 && h < 0.6) ? C_f : C_W));
			has = true;
		} else if (wv > 0.41) {
			col = C_S;
			has = true;
		}
	}

	if (!has) {
		vec3 dry = dry_at(px, py, h);
		bool done = false;
		// The meadow: straw while asleep, a carpet of flowers once awake.
		for (int k = 0; k < site_count; k++) {
			if (site_info[k].x != MEADOW) continue;
			vec4 g = site_geom[k];
			float p = site_info[k].y;
			vec2 d = (pf - g.xy) / (g.zw + vec2(4.0, 3.0));
			float e = length(d) + na * 0.15;
			if (e < 1.0) {
				if (e < p * 1.05) {
					vec3 base = nb > 0.2 ? C_g : C_G;
					vec4 fl = flower(px, py, 0.45);
					col = fl.a > 0.0 ? fl.rgb : tuft(px, py, h, base);
				} else {
					col = (h < 0.25 || abs(nb) < 0.04) ? C_E : C_e;
				}
				done = true;
				break;
			} else if (e < 1.08 && p < 1.0) {
				col = mix(C_e, dry, 0.5);
				done = true;
				break;
			}
		}
		if (!done) {
			float gv = cell.r + na * 0.45;
			if (gv > 0.56) {
				float lv = cell.g + na * 0.4;
				vec3 base = nb > 0.22 ? C_g : C_G;
				vec4 fl = lv > 0.55 ? flower(px, py, 0.09) : vec4(0.0);
				col = fl.a > 0.0 ? fl.rgb : tuft(px, py, h, base);
			} else if (gv > 0.5) {
				col = C_d;
			} else {
				float damp = min(cell.r * 1.4, 0.6);
				vec3 soil = mix(dry, WET_SOIL, damp);
				// Pale grass once the whole stage is alive, less green than the
				// streams' paths so they still stand out.
				float mv = cell.b + (na - 0.5) * 0.5;
				if (mv > 0.5) {
					vec3 pale = nb > 0.22 ? mix(C_g, soil, 0.5) : mix(C_G, soil, 0.45);
					col = h < 0.05 ? mix(C_d, soil, 0.35) : (h > 0.985 ? mix(C_g, soil, 0.2) : pale);
				} else {
					col = soil;
				}
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
