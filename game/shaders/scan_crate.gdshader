shader_type spatial;
render_mode diffuse_burley;
// Rough sawn boxes: the marks of the saw stand across the boards.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float saw = 0.5 + 0.5 * sin(q.y * 900.0 + vnoise(q * 12.0) * 9.0);
	a *= 1.0 - 0.16 * saw * near;
	n.y += (saw - 0.5) * 0.25 * near;
}
#include "surface.gdshaderinc"
