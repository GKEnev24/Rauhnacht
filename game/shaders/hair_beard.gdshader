shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Beards: wirier than hair, lighter round the mouth, with breath frozen on.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	c *= 0.76 + 0.48 * hash(floor(uv.x * 160.0));
	c = mix(c, vec3(0.46, 0.50, 0.55), step(0.93, hash(floor(uv.x * 240.0))) * smoothstep(0.5, 0.1, uv.y) * 0.5);
}
#include "fibre.gdshaderinc"
