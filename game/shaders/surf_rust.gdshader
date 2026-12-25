shader_type spatial;
render_mode diffuse_burley;
// Iron eaten by rust: flakes that lift, orange in their hollows, with bare metal gone.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float flake = fbm(m * 15.0), deep = smoothstep(0.40, 0.62, flake);
	a = mix(a * 0.8, mix(vec3(0.075, 0.028, 0.014), vec3(0.24, 0.085, 0.022), vnoise(m * 90.0)), deep * 0.85);
	n += (vec2(flake, fbm(m * 15.0 + 9.0)) - 0.5) * 0.9;
	o.g = mix(o.g, 1.0, deep);
	metal_ *= 1.0 - deep;
}
#include "surface.gdshaderinc"
