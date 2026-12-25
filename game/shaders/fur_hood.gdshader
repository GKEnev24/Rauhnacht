shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// A fur hood: rime along the rim where breath has caught.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	c = mix(c, vec3(0.40, 0.44, 0.50), smoothstep(0.35, 0.0, uv.y) * step(0.45, hash(floor(uv.x * 190.0))) * 0.45);
}
#include "fibre.gdshaderinc"
