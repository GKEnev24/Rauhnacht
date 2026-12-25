shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A flat cap: tweed flecked with other wools.
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	float fl = hash12(floor(m * 620.0));
	c = mix(c, c * vec3(2.0, 1.7, 1.3), step(0.93, fl) * near);
	c *= 1.0 - 0.45 * step(fl, 0.08) * near;
	bump += (fl - 0.5) * 0.25 * near;
}
#include "garment.gdshaderinc"
