shader_type spatial;
// Clean bone: ivory, with fine cracks along its length.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float crack = smoothstep(0.86, 0.93, vnoise(vec2(q.x * 170.0, q.y * 6.0))) * near;
	c *= 1.0 - 0.55 * crack;
}
#include "bone.gdshaderinc"
