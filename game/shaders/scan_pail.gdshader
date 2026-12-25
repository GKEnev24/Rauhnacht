shader_type spatial;
render_mode diffuse_burley;
// A water pail: swollen dark wood, with a skin of ice on the outside.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float ice = smoothstep(0.55, 0.72, fbm(q * vec2(16.0, 5.0)));
	a = mix(a * 0.80, vec3(0.42, 0.48, 0.54), ice * 0.30);
	o.g = mix(o.g * 0.8, 0.14, ice);
}
#include "surface.gdshaderinc"
