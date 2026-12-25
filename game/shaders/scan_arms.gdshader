shader_type spatial;
render_mode diffuse_burley;
// Fine arms: oiled steel with a blue bloom, and small spots where a thumb left salt.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float spot = smoothstep(0.76, 0.84, vnoise(q * 90.0)) * near;
	float bloom = fbm(q * 12.0);
	a *= mix(vec3(0.92, 0.97, 1.08), vec3(1.05, 1.0, 0.94), bloom);
	a = mix(a, vec3(0.09, 0.042, 0.020), spot * 0.7);
	o.g = clamp(o.g * (0.70 + 0.35 * bloom) + spot * 0.4, 0.24, 1.0);
}
#include "surface.gdshaderinc"
