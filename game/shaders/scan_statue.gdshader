shader_type spatial;
render_mode diffuse_burley;
// A stone saint: rain has eaten the face, crust remains under the folds.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float crust = smoothstep(0.75, 0.40, o.r);
	a = mix(a * 1.06, vec3(0.055, 0.052, 0.050), crust * 0.6);
	n += (vec2(vnoise(q * 140.0), vnoise(q * 140.0 + 8.0)) - 0.5) * 0.4 * near;
}
#include "surface.gdshaderinc"
