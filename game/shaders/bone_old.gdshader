shader_type spatial;
// Bone from the ground: grey, flaking, with moss in its hollows.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float flake = smoothstep(0.52, 0.60, fbm(q * 32.0));
	c = mix(c * 0.86, c * vec3(1.10, 1.10, 1.06), flake);
	c = mix(c, vec3(0.055, 0.070, 0.035), smoothstep(0.64, 0.78, fbm(q * 9.0 + 5.0)) * 0.6);
	rough = 0.92;
}
#include "bone.gdshaderinc"
