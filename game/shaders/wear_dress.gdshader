shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A Sunday dress: finer cloth with a soft bloom, pressed pleats still in it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float pleat = abs(fract(m.x * 9.0) - 0.5);
	c *= 0.88 + 0.24 * smoothstep(0.05, 0.4, pleat);
	bump.x += (fract(m.x * 9.0) - 0.5) * 0.18;
	rough = 0.78;
	shine = 0.24;
}
#include "garment.gdshaderinc"
