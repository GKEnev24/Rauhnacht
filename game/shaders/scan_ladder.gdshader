shader_type spatial;
render_mode diffuse_burley;
// Ladder rungs: pale and hollow in the middle where boots have stood.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float tread = smoothstep(0.42, 0.62, fbm(vec2(w.y * 9.0, 4.0)));
	a = mix(a, vec3(dot(a, vec3(0.333))) * vec3(1.30, 1.20, 1.05), tread * 0.5);
	a = mix(a, vec3(0.045, 0.038, 0.032), smoothstep(0.62, 0.75, fbm(q * 17.0)) * 0.4);
}
#include "surface.gdshaderinc"
