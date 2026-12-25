shader_type spatial;
render_mode diffuse_burley;
// Old oak furniture: wax rubbed into the grain, dark where the polish has gathered.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float wax_ = smoothstep(0.40, 0.65, fbm(q * 7.0));
	o.g = max(o.g * mix(1.0, 0.66, wax_), 0.42);
	a *= mix(0.86, 1.08, wax_) * (1.0 - 0.25 * smoothstep(0.80, 0.9, vnoise(q * vec2(9.0, 160.0))) * near);
}
#include "surface.gdshaderinc"
