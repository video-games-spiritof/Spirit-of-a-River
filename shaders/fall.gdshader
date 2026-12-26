// Falling water: facets of lapis blue sliding down a ribbon, foam on its sides.
// UV: across (-1..1) and along (cells). UV2: when it appears (0..1), random.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

#include "res://shaders/lapis.gdshaderinc"

uniform vec3 deep : source_color;
uniform vec3 light : source_color;
uniform vec3 foam : source_color;
uniform float now;
uniform float progress = 1.0;

varying float across;
varying float along;
varying float shows;
varying flat float rnd;

void vertex() {
	across = UV.x;
	along = UV.y;
	shows = UV2.x;
	rnd = UV2.y;
}

void fragment() {
	if (progress <= 0.0 || shows > progress) {
		discard;
	}
	float slide = floor(along * 1.6 - now * 2.4 + rnd * 7.0);
	float h = fract(sin(slide * 12.9 + rnd * 78.2) * 437.5);
	vec3 c = mix(deep, light, h * 0.9);
	c = mix(c, foam, max(step(0.84, abs(across)), step(0.86, h) * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.5, 0.75, 0.5, 0.0)).xyz);
	ALBEDO = c;
	EMISSION = c * (sky_light(NORMAL, INV_VIEW_MATRIX) + 0.12);
}
