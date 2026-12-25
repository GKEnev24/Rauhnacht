shader_type spatial;
render_mode cull_disabled;
// Limewood: worm holes, and pale wood where the lacquer has chipped off the brow.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	vec2 id = floor(q * 90.0);
	float worm = smoothstep(0.30, 0.18, length(fract(q * 90.0) - 0.5)) * step(0.985, hash12(id)) * near;
	float chip = smoothstep(0.70, 0.73, fbm(q * 30.0 + 7.0));
	c = mix(c, vec3(0.26, 0.19, 0.12), chip * 0.55);
	c *= 1.0 - 0.9 * worm;
}
#include "mask.gdshaderinc"
