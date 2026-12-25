shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// A fur trim: long guard hairs, dark at the skin.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	c *= mix(0.62, 1.18, smoothstep(0.9, 0.2, uv.y));
}
#include "fibre.gdshaderinc"
