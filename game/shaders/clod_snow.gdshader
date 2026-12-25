shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Snow flung up: packed lumps, blue in their shade.
#include "common.gdshaderinc"

vec3 lump(vec2 u, float own) { return mix(vec3(0.82, 0.90, 1.06), vec3(1.05), smoothstep(0.6, -0.5, u.y)) * (0.86 + 0.28 * vnoise(u * 9.0 + own * 50.0)); }
#include "clod.gdshaderinc"
