shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// A mantle of many skins: strips of different beasts lie side by side.
#define FRINGE 0
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void own(inout vec3 c, vec2 uv) {
	float skin_ = hash(floor(uv.x * 7.0) + 3.0);
	c *= mix(vec3(0.80, 0.78, 0.76), vec3(1.16, 1.08, 0.98), skin_);
	c *= mix(0.72, 1.12, smoothstep(0.95, 0.25, uv.y));
}
#include "fibre.gdshaderinc"
