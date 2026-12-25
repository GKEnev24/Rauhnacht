shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Linen strips wound round and round, each edge throwing its own shadow.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float w_ = m.y * 22.0 + m.x * 3.0, e = fract(w_);
	c *= (0.55 + 0.45 * smoothstep(0.0, 0.16, e)) * (0.85 + 0.3 * hash12(vec2(floor(w_), 2.0)));
	bump.y += smoothstep(0.16, 0.0, e) * 0.5;
}
#include "garment.gdshaderinc"
