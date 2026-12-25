shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Worn hide: hair rubbed to the skin in places, stiff with cold.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float bald = smoothstep(0.52, 0.66, fbm(m * 6.0 + 1.0)), hair = vnoise(vec2(m.x * 560.0, m.y * 45.0));
	c *= mix(0.60 + 0.8 * hair, 1.12, bald);
	bump += vec2(hair - 0.5, 0.0) * (1.0 - bald) * 0.7 * near;
	rough = mix(0.95, 0.60, bald);
}
#include "garment.gdshaderinc"
