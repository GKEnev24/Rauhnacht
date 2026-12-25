shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A tongue: wet, rough on top, with a groove down its middle.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	bump += (vec2(vnoise(m * 520.0), vnoise(m * 520.0 + 8.0)) - 0.5) * 0.9;
	c *= 0.75 + 0.5 * vnoise(m * 520.0);
	rough = 0.18;
	shine = 0.6;
}
#include "garment.gdshaderinc"
