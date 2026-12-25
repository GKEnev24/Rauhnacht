shader_type spatial;
render_mode diffuse_burley;
// Split shingles: every one aged by itself, silver above and black where the wet stays under the next.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 c = vec2(m.x / 0.105, m.y / 0.13), id = floor(c);
	float one = hash12(id);
	a *= 0.74 + 0.52 * one;
	a = mix(a, a * vec3(0.86, 0.95, 0.72), smoothstep(0.62, 0.78, fbm(m * 0.9)) * 0.6);
	n.y += (vnoise(vec2(m.x * 150.0, m.y * 4.0)) - 0.5) * 0.3 * near;
}
#include "surface.gdshaderinc"
