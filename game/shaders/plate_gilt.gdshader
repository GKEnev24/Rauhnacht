shader_type spatial;
render_mode cull_disabled;
// Gilt armor: the gold rubbed through to brown on every ridge.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float worn = smoothstep(0.50, 0.68, fbm(q * 26.0));
	c = mix(c * vec3(1.12, 1.0, 0.72), c * vec3(0.52, 0.44, 0.38), worn * 0.7);
	rough = mix(rough * 0.85, 0.62, worn);
}
#include "plate.gdshaderinc"
