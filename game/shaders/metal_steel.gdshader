shader_type spatial;
// Weapon steel: forge-welded, so that a faint water pattern runs through it.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float layer = fbm(vec2(at.y * 9.0, (at.x + at.z) * 60.0) + fbm(q * 14.0) * 3.0);
	c *= 0.88 + 0.24 * smoothstep(0.35, 0.65, layer);
	rough += (layer - 0.5) * 0.10;
}
#include "blade.gdshaderinc"
