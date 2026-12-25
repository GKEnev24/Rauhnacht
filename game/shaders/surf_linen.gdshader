shader_type spatial;
render_mode diffuse_burley;
// Bleached linen: slubs in the thread, creases from the chest it was folded in.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float slub = smoothstep(0.68, 0.9, vnoise(vec2(m.x * 11.0, m.y * 420.0)));
	a *= 1.0 + 0.16 * slub * near;
	vec2 f = abs(fract(m / 0.34) - 0.5);
	float crease = smoothstep(0.018, 0.0, min(f.x, f.y));
	n += sign(fract(m / 0.34) - 0.5) * crease * 0.25;
	a *= 1.0 - 0.10 * crease;
}
#include "surface.gdshaderinc"
