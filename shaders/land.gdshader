// The low-poly ground and cliffs. The mesh is static: streams and basins are
// carved by lowering vertices, and each facet takes one flat colour.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

#include "res://shaders/lapis.gdshaderinc"

uniform sampler2D cells : filter_linear, repeat_disable;
uniform vec3 dry_a : source_color;
uniform vec3 dry_b : source_color;
uniform vec3 dry_c : source_color;
uniform vec3 bed : source_color;
uniform vec3 live_a : source_color;
uniform vec3 live_b : source_color;
uniform vec3 live_c : source_color;
uniform vec3 pale : source_color;

varying flat vec3 facet;

// UV: the facet's centre (cells). UV2.x: how much the vertex is carved.
// UV2.y: the facet's random number, or -1 on the cliffs (coloured by COLOR).
void vertex() {
	VERTEX.y = mix(VERTEX.y, carve(VERTEX.y, shore(VERTEX.xz)), UV2.x);
	if (UV2.y < 0.0) {
		facet = COLOR.rgb;
	} else {
		float r = UV2.y;
		vec4 c = textureLod(cells, UV / GRID, 0.0);
		vec3 dry = r < 0.55 ? dry_a : (r < 0.8 ? dry_b : dry_c);
		float m = r * 0.75 + c.g * 0.35;
		vec3 live = m < 0.45 ? live_a : (m < 0.8 ? live_b : live_c);
		// Facets turn one by one as life spreads.
		vec3 col = mix(dry, mix(pale, live_c, r * 0.5), smoothstep(r * 0.6, r * 0.6 + 0.3, c.b));
		col = mix(col, live, smoothstep(0.25 + r * 0.4, 0.5 + r * 0.4, c.r));
		float dry_bed = smoothstep(0.44, 0.56, textureLod(shores, UV / GRID, 0.0).g);
		col = mix(bed * (0.9 + r * 0.2), col, min(dry_bed, smoothstep(0.3, 0.4, stream_at(UV))));
		facet = col * (0.95 + 0.1 * fract(r * 17.0));
	}
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = n.z < 0.0 ? -n : n;
	ALBEDO = facet;
	EMISSION = facet * sky_light(NORMAL, INV_VIEW_MATRIX);
}
