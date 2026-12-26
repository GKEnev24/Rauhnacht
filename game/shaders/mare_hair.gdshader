shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Mane and tail: coarse, rust-brown at the ends.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float strand = vnoise(vec2((at.x + at.z) * 420.0, at.y * 11.0));
	c = mix(c, c * vec3(2.1, 1.4, 1.0), smoothstep(0.55, 0.85, strand) * 0.6);
}
#include "mare.gdshaderinc"
