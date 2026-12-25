shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Felt: pressed hair with no weave, a sweat line above the brim.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	c *= 0.80 + 0.40 * fbm(m * 330.0);
	c *= 1.0 - 0.30 * smoothstep(0.55, 0.72, fbm(m * vec2(3.0, 12.0)));
	bump += (vec2(vnoise(m * 380.0), vnoise(m * 380.0 + 5.0)) - 0.5) * 0.30 * near;
	rough = 1.0;
}
#include "garment.gdshaderinc"
