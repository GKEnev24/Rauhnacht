shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Saddle, girth and bit: stitched leather, worn iron, a felted blanket.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float st = smoothstep(0.35, 0.15, abs(fract(at.z * 110.0) - 0.5)) * smoothstep(0.004, 0.002, abs(fract(at.y * 9.0) / 9.0 - 0.02));
	c = mix(c, vec3(0.26, 0.21, 0.14), st * 0.45 * near);
	slope += (vec3(vnoise(q * 260.0), vnoise(q * 260.0 + 9.0), 0.5) - 0.5) * 0.25 * near;
}
#include "mare.gdshaderinc"
