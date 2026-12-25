shader_type spatial;
render_mode diffuse_burley;
// Drinking brass: polished on the bowl, wine-dark inside.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float dull = smoothstep(0.42, 0.66, fbm(q * 40.0));
	a *= mix(vec3(1.08, 1.03, 0.95), vec3(0.50, 0.44, 0.38), dull * 0.6);
	o.g = mix(o.g * 0.70, 0.60, dull);
}
#include "surface.gdshaderinc"
