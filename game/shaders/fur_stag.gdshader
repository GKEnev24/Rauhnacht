shader_type spatial;
render_mode cull_disabled;
// A stag: a dark mane down his neck, mud where he has rolled.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float guard = vnoise(vec2(at.x * 300.0 + at.y * 260.0, at.z * 55.0));
	float mane = smoothstep(0.30, 0.75, -at.z) * smoothstep(0.95, 1.20, at.y) * smoothstep(1.62, 1.45, at.y);
	c *= mix(1.0, 0.62 + 0.3 * guard, mane);
	c = mix(c, vec3(0.055, 0.040, 0.028), smoothstep(0.60, 0.74, fbm(at.zy * 2.2)) * smoothstep(0.95, 0.70, at.y) * 0.6);
}
#include "fur.gdshaderinc"
