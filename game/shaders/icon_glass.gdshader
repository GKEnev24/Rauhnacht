shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Green glass, with something warm in it.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = mix(vec3(0.32, 0.50, 0.40), vec3(0.74, 0.34, 0.12), smoothstep(0.48, 0.58, uv.y + (vnoise(uv * 5.0) - 0.5) * 0.06));
	light = vec3(0.10, 0.07, 0.03) * smoothstep(0.4, 0.9, uv.y); gloss = 1.0;
}
#include "icon.gdshaderinc"
