shader_type spatial;
render_mode diffuse_burley;
// Set stones: chiselled faces, moss and ice in the joints.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float lum = dot(a, vec3(0.6));
	a = mix(a, vec3(0.045, 0.060, 0.026), smoothstep(0.20, 0.08, lum) * 0.5 * fbm(m * 2.0));
	n += vec2(vnoise(vec2(m.x * 40.0 + m.y * 40.0, m.y * 6.0)) - 0.5, 0.0) * 0.35 * near;
}
#include "surface.gdshaderinc"
