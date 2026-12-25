shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Old brass, dull in its hollows.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = mix(vec3(0.78, 0.60, 0.32), vec3(0.42, 0.33, 0.20), smoothstep(0.42, 0.66, fbm(uv * 9.0)) * 0.55); gloss = 0.5; metal = 0.7;
}
#include "icon.gdshaderinc"
