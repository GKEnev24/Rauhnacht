shader_type spatial;
// Horn: rings of growth, and a tip that light shines through.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float ring = 0.5 + 0.5 * sin(at.y * 260.0 + fbm(q * 9.0) * 6.0);
	c *= 0.78 + 0.34 * ring;
	slope.y += (ring - 0.5) * 0.22 * near;
	rough *= 0.9 + 0.2 * ring;
}
#include "bone.gdshaderinc"
