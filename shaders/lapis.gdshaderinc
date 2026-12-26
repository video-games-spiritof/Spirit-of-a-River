// Shared by the low-poly shaders: the shore map, carving and sky light.
const float GRID = 24.0;
const float WATER_Y = -0.16;
const float BED_Y = -0.52;

// Distances (cells) from the middle of the water; the waterline is near 0.45.
// R: streams. A: streams before the last change. G: basins. B: site number.
uniform sampler2D shores : filter_linear, repeat_disable;
uniform float shore_mix = 1.0;

float stream_at(vec2 p) {
	vec4 s = textureLod(shores, p / GRID, 0.0);
	return mix(s.a, s.r, shore_mix);
}

float shore(vec2 p) {
	return min(stream_at(p), textureLod(shores, p / GRID, 0.0).g);
}

float carve(float y, float d) {
	return mix(BED_Y, y, smoothstep(0.28, 0.66, d));
}

vec3 sky_light(vec3 view_normal, mat4 inv_view) {
	float up = (mat3(inv_view) * view_normal).y * 0.5 + 0.5;
	return mix(vec3(0.75, 0.6, 0.55), vec3(0.8, 0.9, 1.0), up) * 0.42;
}
