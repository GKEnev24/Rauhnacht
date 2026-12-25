shader_type spatial;
render_mode diffuse_burley;
// Fortress wall: chipped by shot, with powder smoke round the scars.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float scar = smoothstep(0.76, 0.84, vnoise(q * 0.9 + 4.0));
	a = mix(a, a * vec3(1.35, 1.30, 1.22), scar);
	a *= 1.0 - 0.45 * smoothstep(0.60, 0.76, vnoise(q * 0.9 + 4.0)) * (1.0 - scar);
	n += (vec2(fbm(q * 9.0), fbm(q * 9.0 + 3.0)) - 0.5) * scar;
}
#include "surface.gdshaderinc"
