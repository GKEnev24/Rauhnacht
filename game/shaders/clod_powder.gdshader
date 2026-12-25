shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Powder from under a running foot.
#include "common.gdshaderinc"

vec3 lump(vec2 u, float own) { return vec3(1.06, 1.08, 1.10) * (0.92 + 0.16 * vnoise(u * 14.0 + own * 20.0)); }
#include "clod.gdshaderinc"
