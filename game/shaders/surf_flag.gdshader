shader_type spatial;
render_mode diffuse_burley;
// Cobbles: domed and rubbed smooth by wheels, with frozen dirt between.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float lum = dot(a, vec3(0.8));
	o.g *= mix(1.0, 0.72, smoothstep(0.10, 0.30, lum));
	a = mix(a, vec3(0.040, 0.034, 0.028), smoothstep(0.12, 0.03, lum) * 0.6);
	n += (vec2(vnoise(m * 120.0), vnoise(m * 120.0 + 70.0)) - 0.5) * 0.25 * near;
}
#include "surface.gdshaderinc"
