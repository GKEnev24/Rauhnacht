shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Frost racing outwards: needles of ice point the way it runs.
#include "common.gdshaderinc"

float front_(vec2 way, vec2 u, float k) { return 0.35 + 1.5 * pow(vnoise(vec2(atan(way.y, way.x) * 22.0, 4.0)), 3.0) + 0.4 * vnoise(u * 40.0); }
#include "ring.gdshaderinc"
