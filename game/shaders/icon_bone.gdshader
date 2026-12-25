shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Bone and antler.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.86, 0.79, 0.64) * (0.80 + 0.35 * fbm(uv * 10.0));
	c = mix(c, vec3(0.42, 0.31, 0.20), smoothstep(0.72, 0.42, h) * 0.55 + smoothstep(0.80, 0.90, vnoise(vec2(uv.x * 70.0, uv.y * 12.0))) * 0.3); gloss = 0.4;
}
#include "icon.gdshaderinc"
