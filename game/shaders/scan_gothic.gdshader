shader_type spatial;
render_mode diffuse_burley;
// Carved walnut: dust lies in the depth of the carving, the raised parts shine.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float high = smoothstep(0.35, 0.75, o.r);
	a = mix(mix(a, vec3(0.16, 0.145, 0.125), 0.30), a, high);
	o.g *= mix(1.1, 0.62, high);
}
#include "surface.gdshaderinc"
