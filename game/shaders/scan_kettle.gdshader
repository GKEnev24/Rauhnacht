shader_type spatial;
render_mode diffuse_burley;
// A pot from the fire: soot from below, scoured bright above.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float soot = smoothstep(0.16, 0.02, w.y + (fbm(q * 14.0) - 0.5) * 0.12);
	a *= 1.0 - 0.85 * soot;
	o.g = mix(o.g, 0.95, soot);
	o.b *= 1.0 - 0.8 * soot;
}
#include "surface.gdshaderinc"
