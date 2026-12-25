shader_type spatial;
render_mode diffuse_burley;
// Wrought iron: black scale from the forge, hammer marks, and brown where hands do not reach.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float dent = fbm(m * 26.0);
	n += (vec2(dent, fbm(m * 26.0 + 30.0)) - 0.5) * 0.5;
	float rusty = smoothstep(0.58, 0.72, fbm(m * 7.0 + 12.0));
	a = mix(a, vec3(0.115, 0.050, 0.022) * (0.6 + 0.8 * dent), rusty * 0.75);
	o.g = mix(o.g * 0.75, 0.95, rusty);
	metal_ *= 1.0 - 0.8 * rusty;
}
#include "surface.gdshaderinc"
