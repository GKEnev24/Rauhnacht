shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// A veil: linen so thin that the light goes on through it.
#define THROUGH
#include "common.gdshaderinc"

void own(inout vec3 c, inout vec2 bump, inout float rough, inout float shine, inout float through, vec2 m, vec3 at, float near) {
	c *= 0.94 + 0.12 * vnoise(vec2(m.x * 900.0, m.y * 30.0));
	bump += (vec2(fbm(m * 8.0), fbm(m * 8.0 + 3.0)) - 0.5) * 0.25;
	rough = 0.85;
	through = 0.35;
}
#include "garment.gdshaderinc"
