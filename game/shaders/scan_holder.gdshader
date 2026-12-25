shader_type spatial;
render_mode diffuse_burley;
// Altar brass: runs of cold wax over a dull gold.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float drip = smoothstep(0.64, 0.72, fbm(vec2(q.x * 90.0, q.y * 12.0)));
	a = mix(a, vec3(0.50, 0.44, 0.33), drip * 0.55);
	o.g = mix(o.g, 0.55, drip);
	o.b *= 1.0 - drip;
}
#include "surface.gdshaderinc"
