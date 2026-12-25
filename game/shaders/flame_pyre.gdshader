shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// A wood fire: it breathes from below, in slow heaves.
#include "common.gdshaderinc"

float lick(vec2 uv, float seed, float t) { return 0.90 + 0.16 * sin(t * 1.7 + seed * 20.0 - (1.0 - uv.y) * 3.0) * (1.0 - uv.y); }
#include "flame.gdshaderinc"
