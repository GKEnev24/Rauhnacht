shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_never, shadows_disabled;
// Eyebrows.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	c *= 0.80 + 0.4 * vnoise(q * vec2(400.0, 40.0));
}
#include "brow.gdshaderinc"
