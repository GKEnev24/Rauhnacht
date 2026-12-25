shader_type spatial;
render_mode diffuse_burley;
// Hearth stones: burnt red near the fire, black with fat and smoke.
#define OWN
#define SCAN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 q = vec2(w.x + w.z * 0.7, w.y + w.z * 0.4);
	float burnt = smoothstep(0.42, 0.66, fbm(q * 5.0));
	a = mix(a * 0.60, a * vec3(1.05, 0.70, 0.55), burnt);
	a = mix(a, vec3(0.20, 0.195, 0.19), smoothstep(0.66, 0.78, fbm(q * 11.0 + 5.0)) * 0.5);
}
#include "surface.gdshaderinc"
