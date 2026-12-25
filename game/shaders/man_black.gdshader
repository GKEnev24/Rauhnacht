shader_type spatial;
// A gaming man of bog oak: black, with an open grain.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float pore = smoothstep(0.70, 0.86, vnoise(vec2(q.x * 900.0, q.y * 90.0)));
	c *= 1.0 - 0.5 * pore;
	c += vec3(0.010, 0.007, 0.004) * vnoise(q * 160.0);
	rough = 0.34 + 0.3 * pore;
}
#include "bone.gdshaderinc"
