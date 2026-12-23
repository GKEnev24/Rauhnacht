shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// The finest hairs, thinner than a pixel: blended over what fibre.gdshader draws solid.
#define FRINGE 1
#include "fibre.gdshaderinc"
