shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Baked crust, flour in its cracks.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = mix(vec3(0.84, 0.60, 0.32), vec3(0.50, 0.26, 0.10), smoothstep(0.55, 0.95, h) * 0.7 * (0.6 + 0.8 * fbm(uv * 8.0)));
	c = mix(c, vec3(0.95, 0.88, 0.76), smoothstep(0.62, 0.76, fbm(uv * 30.0)) * 0.45);
	slope += (vec2(vnoise(uv * 50.0), vnoise(uv * 50.0 + 4.0)) - 0.5) * 0.14; gloss = 0.15;
}
#include "icon.gdshaderinc"
