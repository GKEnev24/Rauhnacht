shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// A torch: pitch spits, and now and then it gutters.
#include "common.gdshaderinc"

float lick(vec2 uv, float seed, float t) { return 0.82 + 0.22 * vnoise(vec2(t * 5.0 + seed * 40.0, 1.0)) + 0.14 * step(0.93, vnoise(vec2(t * 11.0, seed * 60.0))); }
#include "flame.gdshaderinc"
