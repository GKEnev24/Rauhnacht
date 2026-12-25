shader_type spatial;
render_mode diffuse_burley;
// Painted wood: the paint has flaked to the bare board where people sat.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float flake = smoothstep(0.56, 0.60, fbm(q * 13.0) * 0.6 + fbm(q * 41.0) * 0.4);
	a = mix(a, vec3(0.20, 0.155, 0.110) * (0.7 + 0.6 * vnoise(q * vec2(12.0, 190.0))), flake * 0.6);
	o.g = mix(o.g * 0.8, 0.95, flake);
}
#include "surface.gdshaderinc"
