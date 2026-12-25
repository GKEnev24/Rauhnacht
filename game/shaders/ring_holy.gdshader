shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light from the bell: rings within the ring, as on water.
#include "common.gdshaderinc"

float front_(vec2 way, vec2 u, float k) { return 0.70 + 0.55 * sin(length(u) * 70.0 - k * 40.0); }
#include "ring.gdshaderinc"
