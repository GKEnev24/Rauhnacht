shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A winter coat: thick fulled cloth, wet through on the shoulders.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float damp = smoothstep(1.15, 1.45, at.y + (fbm(m * 5.0) - 0.5) * 0.3);
	c *= (0.80 + 0.40 * fbm(m * 260.0)) * mix(1.0, 0.72, damp);
	rough = mix(rough, 0.68, damp * 0.7);
}
#include "garment.gdshaderinc"
