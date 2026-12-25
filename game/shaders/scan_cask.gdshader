shader_type spatial;
render_mode diffuse_burley;
// A cask: staves black with old wine near the bung, rust running from the hoops.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float run = smoothstep(0.52, 0.72, fbm(vec2(q.x * 22.0, q.y * 2.0)));
	a = mix(a, a * vec3(0.42, 0.24, 0.22), run * 0.65);
	o.g *= 1.0 - 0.35 * run;
}
#include "surface.gdshaderinc"
