shader_type spatial;
render_mode diffuse_burley;
// Floor slabs over graves: dished by feet, with the scratches of iron-shod boots.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float walk = smoothstep(0.38, 0.62, fbm(w.xz * 0.45 + 9.0));
	o.g *= mix(1.0, 0.70, walk);
	float s1 = smoothstep(0.86, 0.93, vnoise(vec2(m.x * 3.0 + m.y * 8.0, m.y * 210.0 - m.x * 70.0)));
	a *= 1.0 + 0.5 * s1 * near * walk;
	n.y += s1 * 0.25 * near;
}
#include "surface.gdshaderinc"
