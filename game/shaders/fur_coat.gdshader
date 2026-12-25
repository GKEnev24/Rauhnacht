shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// A shaggy coat: matted into locks by melted snow.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	float mat_ = hash(floor(uv.x * 26.0));
	c *= mix(0.60, 1.10, mat_) * mix(0.80, 1.06, smoothstep(0.9, 0.2, uv.y));
}
#include "fibre.gdshaderinc"
