shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Fire: white at the root, red at the tips.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	float t = clamp(uv.y * 1.15 - 0.12 + (fbm(uv * 6.0) - 0.5) * 0.35 + (h - 0.6) * 0.4, 0.0, 1.0);
	c = vec3(0.25, 0.05, 0.02);
	light = mix(vec3(0.62, 0.10, 0.02), vec3(1.0, 0.52, 0.12), smoothstep(0.15, 0.6, t)) + vec3(0.0, 0.32, 0.40) * smoothstep(0.62, 1.0, t); gloss = 0.0;
}
#include "icon.gdshaderinc"
