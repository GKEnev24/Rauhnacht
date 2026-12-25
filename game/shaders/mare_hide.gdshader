shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// The mare's coat: thick for winter, damp under the girth, dust on her croup.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float damp = smoothstep(0.16, 0.05, abs(at.z + 0.18)) * smoothstep(1.15, 0.85, at.y);
	c *= 1.0 - 0.35 * damp;
	rough = mix(rough, 0.38, damp * 0.6);
	c *= 0.92 + 0.16 * fbm(at.zy * vec2(3.0, 5.0));
}
#include "mare.gdshaderinc"
