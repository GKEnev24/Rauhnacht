shader_type spatial;
render_mode diffuse_burley;
// Human eyes: fine red threads in the corners, from smoke and no sleep.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	vec2 d = at.xy * 26.0;
	float thread = pow(1.0 - abs(vnoise(d * vec2(3.0, 9.0) + vnoise(d * 4.0) * 3.0) * 2.0 - 1.0), 14.0);
	float white = smoothstep(0.18, 0.30, dot(c, vec3(0.333)));
	c = mix(c, vec3(0.30, 0.06, 0.05), thread * white * 0.30);
}
#include "eye.gdshaderinc"
