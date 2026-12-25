shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A stuffed jack: linen faded by sun, rust from the mail that was worn above it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float ru = smoothstep(0.60, 0.72, fbm(m * 11.0 + 14.0));
	c = mix(c, c * vec3(0.85, 0.52, 0.34), ru * 0.6);
	c *= 0.88 + 0.24 * vnoise(vec2(m.x * 40.0, m.y * 700.0));
}
#include "garment.gdshaderinc"
