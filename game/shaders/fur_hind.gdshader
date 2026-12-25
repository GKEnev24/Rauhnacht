shader_type spatial;
render_mode cull_disabled;
// A hind in winter: grey-brown, each hair banded, paler round the belly.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float guard = vnoise(vec2(at.x * 300.0 + at.y * 260.0, at.z * 55.0));
	c *= mix(vec3(0.86, 0.88, 0.94), vec3(1.10, 1.04, 0.96), guard);
}
#include "fur.gdshaderinc"
