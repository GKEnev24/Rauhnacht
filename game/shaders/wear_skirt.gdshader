shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A heavy skirt: loden with a nap, darker along the hem where it has dragged.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float hem = smoothstep(0.55, 0.10, at.y + (fbm(m * 6.0) - 0.5) * 0.2);
	c = mix(c, c * vec3(0.55, 0.52, 0.50), hem);
	c *= 0.82 + 0.36 * fbm(m * vec2(180.0, 60.0));
}
#include "garment.gdshaderinc"
