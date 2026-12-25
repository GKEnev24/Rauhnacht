shader_type spatial;
render_mode cull_disabled;
// A mountain hare: not all white yet, brown still along the back.
#define SHELLS
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float brown = smoothstep(0.20, 0.27, at.y) * smoothstep(0.35, 0.65, fbm(at.zx * 14.0));
	c = mix(c, c * vec3(0.62, 0.50, 0.40), brown * 0.7);
	c *= 0.84 + 0.32 * vnoise(vec2(at.x * 700.0, at.z * 160.0));
}
#include "beast.gdshaderinc"
