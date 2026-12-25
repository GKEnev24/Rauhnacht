shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_never, shadows_disabled;
// Lashes: darker than brows, a little wet from the cold.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	c *= 0.55;
	rough = 0.42;
}
#include "brow.gdshaderinc"
