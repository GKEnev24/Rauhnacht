shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Saddle, girth and bit: stitched leather, worn iron, a felted blanket.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	slope += (vec3(vnoise(q * 260.0), vnoise(q * 260.0 + 9.0), 0.5) - 0.5) * 0.12 * near;
}
#include "mare.gdshaderinc"
