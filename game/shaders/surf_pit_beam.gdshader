shader_type spatial;
render_mode diffuse_burley;
// Mine timber: black with wet, white mould creeping from the joints.
#define NEAR_FADE
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float mould = smoothstep(0.64, 0.76, fbm(m * vec2(5.0, 2.4) + 4.0)) * (0.4 + 0.6 * vnoise(m * 90.0));
	a = mix(a, vec3(0.34, 0.36, 0.34), mould * 0.45);
	o.g *= mix(0.60, 1.0, mould);
	n.x += (vnoise(vec2(m.x * 120.0, m.y * 4.0)) - 0.5) * 0.5 * near;
}
#include "surface.gdshaderinc"
