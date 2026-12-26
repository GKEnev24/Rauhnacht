shader_type spatial;
render_mode cull_disabled;
// A herdsman's dog: a black blanket over back and flanks, brown legs and cheeks, a dark mask that has gone grey at the chin.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float band = vnoise(vec2(at.x * 190.0 + at.y * 210.0, at.z * 40.0));
	float patchy = fbm(at.zy * vec2(8.0, 11.0));
	float head = smoothstep(0.30, 0.345, -at.z);
	// The blanket hangs lower on the flank than on shoulder and thigh
	float hem = 0.385 + 0.060 * smoothstep(0.07, 0.20, -at.z) + 0.030 * smoothstep(0.17, 0.27, at.z) + 0.035 * (patchy - 0.5) + 0.018 * (band - 0.5);
	float blanket = smoothstep(hem - 0.016, hem + 0.022, at.y) * (1.0 - head);
	blanket = max(blanket, smoothstep(0.27, 0.33, at.z) * step(at.y, 0.40) * 0.75 * smoothstep(0.02, 0.06, at.z - 0.27)); // and the brush
	// Brow, bridge and muzzle
	float line = at.y - (0.528 - (-at.z - 0.370) * 0.27);
	float mask = head * max(smoothstep(-0.004, 0.012, line), smoothstep(0.405, 0.440, -at.z) * smoothstep(-0.034, -0.020, line));
	float dark = max(blanket, mask * 0.85);
	c *= 0.74 + 0.42 * band * band + 0.16 * patchy;
	float hair_ = dot(c, vec3(0.45, 0.45, 0.10));
	c = mix(c, vec3(0.200, 0.182, 0.172) * hair_ * (0.55 + 1.1 * band * band), dark);
	// An old dog: frost round the mouth
	c = mix(c, vec3(1.25, 1.18, 1.08) * hair_ * (0.7 + 0.5 * band), smoothstep(0.405, 0.450, -at.z) * smoothstep(-0.024, -0.036, line) * 0.75);
	// A strap of old leather, half lost in the hair
	float strap = smoothstep(0.011, 0.008, abs(-at.z - 0.262 - (at.y - 0.47) * -0.42)) * smoothstep(0.36, 0.38, at.y);
	c = mix(c, vec3(0.034, 0.015, 0.009) * (0.7 + 0.5 * band), strap * 0.9);
	rough = mix(rough, rough * 0.84, blanket);
}
#include "fur.gdshaderinc"
