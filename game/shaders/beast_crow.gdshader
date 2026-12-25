shader_type spatial;
render_mode cull_disabled;
// A crow: black that is blue and violet when it turns to the light.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float shaft = smoothstep(0.90, 1.0, vnoise(vec2(at.x * 520.0, at.z * 18.0)));
	c += vec3(0.018, 0.012, 0.034) * vnoise(at.xz * 70.0);
	c *= 1.0 - 0.4 * shaft * near;
	rough *= 0.86;
}
#include "beast.gdshaderinc"
