// Lighting and atmosphere, applied when a stage (or the map) is drawn to the
// screen: soft glow, drifting cloud shadows, light shafts, colour grading, a
// slow time-of-day tint and a vignette. Cheap enough for old laptops.
shader_type canvas_item;

uniform float time_s = 0.0;
// Size of the source picture in pixels (cloud size stays stable).
uniform vec2 canvas = vec2(384.0, 266.0);
uniform vec4 tint = vec4(1.0);
uniform float glow = 1.0;
uniform float clouds = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 3; k++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec3 c = base.rgb;
	vec2 texel = TEXTURE_PIXEL_SIZE;

	// Soft glow: bright pixels (water sparkles, flowers, blossoms) bleed light.
	vec3 g = vec3(0.0);
	vec3 lw = vec3(0.299, 0.587, 0.114);
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.7854;
		vec2 dir = vec2(cos(a), sin(a));
		vec3 s1 = texture(TEXTURE, UV + dir * texel * 2.0).rgb;
		vec3 s2 = texture(TEXTURE, UV + dir * texel * 4.5).rgb;
		g += s1 * max(dot(s1, lw) - 0.84, 0.0);
		g += 0.6 * s2 * max(dot(s2, lw) - 0.84, 0.0);
	}
	c += g * glow * 0.45;

	// Cloud shadows drifting slowly over the land.
	vec2 p = UV * canvas / 110.0 + vec2(time_s * 0.018, time_s * 0.009);
	float cl = smoothstep(0.42, 0.78, fbm(p));
	c *= 1.0 - cl * clouds * 0.24;

	// Faint diagonal light shafts.
	float ray = sin((UV.x * 0.7 + UV.y) * 7.0 - time_s * 0.12) * 0.5 + 0.5;
	c += vec3(1.0, 0.94, 0.78) * pow(ray, 8.0) * 0.05 * clouds;

	// Colour grading: a touch more saturation, cool violet shadows, warm highlights.
	float l = dot(c, lw);
	c = mix(vec3(l), c, 1.03);
	c = mix(c * vec3(0.93, 0.94, 1.05), c * vec3(1.02, 1.0, 0.97), smoothstep(0.15, 0.85, l));
	c *= tint.rgb;

	// Vignette.
	vec2 q = SCREEN_UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.45;

	COLOR = vec4(c, COLOR.a);
}
