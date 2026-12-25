shader_type spatial;
// Black steel: blued by heat, straw and violet where it was hottest.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float heat = fbm(q * 7.0 + 3.0);
	c *= mix(vec3(0.70, 0.78, 1.10), vec3(1.10, 0.82, 0.62), smoothstep(0.45, 0.62, heat));
	c *= mix(vec3(1.0), vec3(1.0, 0.72, 1.12), smoothstep(0.06, 0.0, abs(heat - 0.52)));
}
#include "blade.gdshaderinc"
