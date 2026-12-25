shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Scales: silver below, olive on the back.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	vec2 q = uv * vec2(34.0, 40.0);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	float sc = length(fract(q) - vec2(0.3, 0.5));
	c = mix(vec3(0.34, 0.38, 0.27), vec3(0.80, 0.84, 0.84), smoothstep(0.36, 0.62, uv.y)) * (0.72 + 0.45 * smoothstep(0.65, 0.25, sc)); gloss = 0.75; metal = 0.25;
}
#include "icon.gdshaderinc"
