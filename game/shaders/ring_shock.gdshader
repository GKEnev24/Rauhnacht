shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A blow through the ground: the front breaks into clods.
#include "common.gdshaderinc"

float front_(vec2 way, vec2 u, float k) { return 0.55 + 0.9 * smoothstep(0.40, 0.60, vnoise(way * 14.0 + 3.0)); }
#include "ring.gdshaderinc"
