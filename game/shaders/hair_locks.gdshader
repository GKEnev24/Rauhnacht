shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Hair of the head: locks of one colour never are, and grey shows at the roots.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	c *= 0.84 + 0.32 * hash(floor(uv.x * 38.0));
	c = mix(c, vec3(dot(c, vec3(0.333))) * 1.12, smoothstep(0.80, 1.0, uv.y) * 0.3);
}
#include "fibre.gdshaderinc"
