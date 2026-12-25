shader_type spatial;
render_mode diffuse_burley;
// Turned wood: fine rings left by the lathe, oiled by hands.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float lathe = vnoise(vec2(w.y * 700.0, 2.0));
	n.y += (lathe - 0.5) * 0.30 * near;
	o.g *= 0.72 + 0.2 * fbm(q * 9.0);
	a *= 0.92 + 0.16 * lathe * near;
}
#include "surface.gdshaderinc"
