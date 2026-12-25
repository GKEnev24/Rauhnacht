shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Black iron, forged.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.40, 0.40, 0.43) * (0.70 + 0.6 * fbm(uv * 16.0));
	c = mix(c, vec3(0.42, 0.22, 0.11), smoothstep(0.58, 0.74, fbm(uv * 11.0 + 7.0)) * 0.6);
	slope += (vec2(fbm(uv * 26.0), fbm(uv * 26.0 + 9.0)) - 0.5) * 0.16; gloss = 0.45; metal = 0.7;
}
#include "icon.gdshaderinc"
