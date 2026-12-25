shader_type spatial;
render_mode cull_disabled;
// A fox: red over grey wool, and the wool shows where the wind parts it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float guard = vnoise(vec2(at.x * 300.0 + at.y * 260.0, at.z * 55.0));
	float parted = smoothstep(0.62, 0.76, fbm(at.zy * vec2(7.0, 9.0) + TIME * 0.15));
	c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(0.95, 0.90, 0.86), parted * 0.45);
	c = mix(vec3(dot(c, vec3(0.4, 0.5, 0.1))), c, 0.72) * (0.70 + 0.28 * guard);
}
#include "fur.gdshaderinc"
