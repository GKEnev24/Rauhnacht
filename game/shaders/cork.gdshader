shader_type spatial;
// The float: a peeled stick painted red above and left bare below, wet up to the waterline.
#include "common.gdshaderinc"
varying vec3 at;
void vertex() { at = VERTEX; VERTEX.xz *= 0.55 + 0.45 * smoothstep(-0.03, 0.0, VERTEX.y); }
void fragment() {
	float red = smoothstep(0.004, 0.006, at.y + 0.002 * vnoise(at.xz * 300.0));
	vec3 c = mix(vec3(0.42, 0.31, 0.18), vec3(0.45, 0.035, 0.02), red);
	c *= 0.7 + 0.5 * vnoise(vec2(at.x * 400.0, at.y * 90.0));
	float wet = smoothstep(0.004, -0.006, at.y);
	ALBEDO = c * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(0.55, 0.12, wet);
}
