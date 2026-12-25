shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Pebbles and frozen earth, jumping on shaking ground.
#include "common.gdshaderinc"

vec3 lump(vec2 u, float own) { return mix(vec3(0.34, 0.28, 0.23), vec3(0.95), step(0.55, own)) * (0.7 + 0.6 * vnoise(u * 6.0 + own * 30.0)); }
#include "clod.gdshaderinc"
