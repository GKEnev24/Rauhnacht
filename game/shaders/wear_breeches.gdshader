shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Wool breeches: a diagonal twill, bagged and shiny at the seat and knee.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float tw = 0.5 + 0.5 * sin((m.x + m.y) * 1500.0);
	c *= 1.0 - 0.22 * tw * near;
	bump += (tw - 0.5) * 0.25 * near;
	rough = mix(rough, 0.70, smoothstep(0.55, 0.7, fbm(m * 4.0 + 6.0)) * 0.6);
}
#include "garment.gdshaderinc"
