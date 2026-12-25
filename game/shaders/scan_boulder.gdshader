shader_type spatial;
render_mode diffuse_burley;
// A boulder in the open: rings of grey lichen, and a black line where the snow melts off.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	vec2 c = floor(q * 4.0), f = q * 4.0 - c - 0.5 - (vec2(hash12(c), hash12(c + 5.0)) - 0.5) * 0.6;
	float r = length(f) + (fbm(q * 28.0) - 0.5) * 0.18, disc = smoothstep(0.26, 0.22, r) * step(0.55, hash12(c + 9.0));
	a = mix(a, vec3(0.24, 0.25, 0.20) * (0.7 + 0.6 * smoothstep(0.10, 0.24, r)), disc * 0.55);
	a *= 1.0 - 0.35 * smoothstep(0.55, 0.72, fbm(vec2(q.x * 3.0, q.y * 0.6)));
}
#include "surface.gdshaderinc"
