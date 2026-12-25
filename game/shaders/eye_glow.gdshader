shader_type spatial;
render_mode diffuse_burley;
// Eyes of the others: what burns in them moves like oil on water.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float swirl = fbm(at.xy * 40.0 + vec2(TIME * 0.5, -TIME * 0.35));
	fire *= 0.55 + 0.95 * swirl;
}
#include "eye.gdshaderinc"
