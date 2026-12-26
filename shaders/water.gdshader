// Lapis water: flat facets that shimmer, with a white line along the banks.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

#include "res://shaders/lapis.gdshaderinc"

uniform vec3 deep : source_color;
uniform vec3 light : source_color;
uniform vec3 foam : source_color;
uniform float now;
uniform float fill[12];
// The Tigris fills from left to right (0: not on this stage).
uniform int tigris = 0;

varying flat float rnd;
varying vec2 at;
varying flat float level;

void vertex() {
	rnd = UV2.y;
	at = VERTEX.xz;
	int k = int(texelFetch(shores, ivec2(clamp(UV / GRID, 0.0, 0.999) * vec2(textureSize(shores, 0))), 0).b + 0.5);
	level = fill[clamp(k, 0, 11)];
	if (tigris > 0 && k == tigris) {
		level = clamp((level * 1.15 - UV.x / GRID) * 9.0, 0.0, 1.0);
	}
	float s = stream_at(VERTEX.xz);
	VERTEX.y = s < 0.8 ? WATER_Y : mix(BED_Y - 0.05, WATER_Y, level);
}

void fragment() {
	float s = stream_at(at);
	float b = textureLod(shores, at / GRID, 0.0).g;
	if (level < 0.01) {
		b = 9.0;
	}
	float d = min(s, b);
	if (d > 0.62) {
		discard;
	}
	vec3 c = mix(deep, light, 0.15 + 0.6 * rnd * step(0.35, sin(rnd * 40.0 + now * 0.9)));
	float edge = s < 0.8 || level > 0.97 ? smoothstep(0.375, 0.395, d) : 0.0;
	c = mix(c, foam, edge * 0.95);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = c;
	EMISSION = c * (sky_light(NORMAL, INV_VIEW_MATRIX) + 0.12);
}
