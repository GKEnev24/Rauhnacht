shader_type spatial;
// A gaming man of boxwood: turned, oiled, yellow from hands.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float ring = vnoise(vec2(length(at.xz) * 1400.0, 1.0));
	c *= vec3(1.10, 0.98, 0.76) * (0.86 + 0.28 * ring);
	rough = 0.40;
}
#include "bone.gdshaderinc"
