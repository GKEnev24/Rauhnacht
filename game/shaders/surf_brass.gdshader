shader_type spatial;
render_mode diffuse_burley;
// Cast brass: bright on the edges that are touched, brown and green in the hollows.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float tarnish = smoothstep(0.36, 0.66, fbm(m * 11.0));
	a *= mix(vec3(1.10, 1.06, 1.0), vec3(0.42, 0.40, 0.36), tarnish * 0.7);
	a = mix(a, vec3(0.055, 0.130, 0.100), smoothstep(0.72, 0.82, fbm(m * 19.0 + 6.0)) * 0.5);
	o.g = mix(0.30, 0.62, tarnish);
	n += (vec2(vnoise(m * 300.0), vnoise(m * 300.0 + 20.0)) - 0.5) * 0.10 * near;
}
#include "surface.gdshaderinc"
