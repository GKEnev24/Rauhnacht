shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A shawl: loose thick yarn, open enough to see the shadow through it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	vec2 k = fract(m * 150.0) - 0.5;
	float hole = smoothstep(0.30, 0.48, max(abs(k.x), abs(k.y))) * near;
	c *= 1.0 - 0.55 * hole;
	bump += k * 0.6 * near;
	c *= 0.88 + 0.24 * vnoise(m * 500.0);
}
#include "garment.gdshaderinc"
