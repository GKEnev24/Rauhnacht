shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Snow off a bough: loose crystals, with needles among them.
#include "common.gdshaderinc"

vec3 lump(vec2 u, float own) { return own > 0.93 ? vec3(0.10, 0.13, 0.08) : vec3(1.02, 1.03, 1.05) * (0.75 + 0.5 * step(0.35, hash12(floor(u * 9.0) + own * 60.0))); }
#include "clod.gdshaderinc"
