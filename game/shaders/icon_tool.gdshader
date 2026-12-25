shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Steel on an ash haft: whatever is thin is wood.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	vec3 wood = vec3(0.56, 0.36, 0.20) * (0.75 + 0.5 * vnoise(vec2((uv.x + uv.y) * 90.0, (uv.x - uv.y) * 12.0)));
	vec3 iron = vec3(0.64, 0.67, 0.72) * (0.82 + 0.36 * fbm(uv * 22.0));
	float m = smoothstep(0.10, 0.45, broad);
	c = mix(wood, iron, m); gloss = mix(0.2, 0.75, m); metal = 0.9 * m;
}
#include "icon.gdshaderinc"
