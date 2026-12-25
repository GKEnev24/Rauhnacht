shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// The finest hairs, thinner than a pixel: blended over what the locks draw solid.
#define FRINGE 1
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void own(inout vec3 c, vec2 uv) { c *= 0.9 + 0.2 * hash(floor(uv.x * 90.0)); }
#include "fibre.gdshaderinc"
