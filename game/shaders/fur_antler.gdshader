shader_type spatial;
render_mode cull_disabled;
// Antlers: pearled near the skull, furrowed, polished white at the points.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float furrow = vnoise(vec2((at.x + at.z) * 190.0, at.y * 16.0));
	c *= 0.72 + 0.50 * furrow;
	slope += vec3(furrow - 0.5, 0.0, furrow - 0.5) * 0.6 * near;
	rough = mix(0.62, 0.36, smoothstep(2.35, 2.6, at.y));
}
#include "fur.gdshaderinc"
