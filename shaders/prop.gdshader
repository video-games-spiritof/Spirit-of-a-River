// Low-poly objects with painted vertices. In a MultiMesh, INSTANCE_CUSTOM is
// (birth time, death time or 0, 1, sway) so plants grow, shrink and sway on the GPU.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

#include "res://shaders/lapis.gdshaderinc"

uniform float now;
uniform float fade = 1.0;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	if (k.z > 0.5) {
		float t = clamp((now - k.x) / 0.9, 0.0, 1.0) - 1.0;
		float size = 1.0 + 2.2 * t * t * t + 1.2 * t * t;
		if (k.y > 0.0) {
			size *= 1.0 - clamp((now - k.y) / 0.35, 0.0, 1.0);
		}
		VERTEX *= max(size, 0.0001);
		vec3 o = MODEL_MATRIX[3].xyz;
		VERTEX.xz += vec2(1.0, 0.6) * sin(now * 1.1 + o.x * 0.5 + o.z * 0.4) * 0.03 * k.w * max(VERTEX.y, 0.0);
	}
}

void fragment() {
	// Fading objects dissolve through a fine grid, so nothing needs sorting.
	vec2 g = mod(FRAGCOORD.xy, 4.0);
	if (fade < 1.0 && fract((g.x * 5.0 + g.y * 7.0) / 16.0) + 0.03 > fade) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * sky_light(NORMAL, INV_VIEW_MATRIX);
}
