shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// No fire that wood makes: threads of dark run up through it.
#include "common.gdshaderinc"

float lick(vec2 uv, float seed, float t) { return 1.05 - 0.55 * smoothstep(0.62, 0.80, vnoise(vec2(uv.x * 16.0 + seed * 9.0, uv.y * 5.0 + t * 1.4))); }
#include "flame.gdshaderinc"
