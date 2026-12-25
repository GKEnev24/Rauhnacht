shader_type spatial;
render_mode diffuse_burley;
// Slate: thin leaves of stone, blue and violet by turns, with a wet shine on the smooth ones.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 c = vec2(m.x / 0.24, m.y / 0.17);
	c.x += 0.5 * mod(floor(c.y), 2.0);
	vec2 id = floor(c), f = fract(c);
	float one = hash12(id), gap = smoothstep(0.05, 0.0, min(f.x, 1.0 - f.x)) + smoothstep(0.10, 0.0, f.y);
	a *= mix(vec3(0.88, 0.94, 1.10), vec3(1.12, 0.98, 1.06), one) * (0.75 + 0.5 * hash12(id + 9.0)) * (1.0 - 0.6 * min(gap, 1.0));
	o.g *= mix(0.60, 1.0, one);
	n += vec2(one - 0.5, 0.16) * 0.4;
}
#include "surface.gdshaderinc"
