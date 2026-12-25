shader_type spatial;
render_mode cull_disabled;
// A wolf in winter: every hair is banded, so the grey is never one grey; a dark saddle and pale cheeks.
#include "common.gdshaderinc"

void own(inout vec3 c, inout float rough, inout vec3 slope, inout vec3 fire, vec3 at, vec2 q, float near) {
	float band = vnoise(vec2(at.x * 210.0 + at.y * 240.0, at.z * 46.0));
	float patchy = fbm(at.zy * vec2(9.0, 12.0));
	float saddle = smoothstep(0.455, 0.500, at.y - 0.03 * patchy) * smoothstep(-0.27, -0.10, at.z) * smoothstep(0.42, 0.25, at.z);
	c *= mix(1.0, 0.30 + 0.34 * band, saddle * 0.85);
	c *= 0.62 + 0.62 * band * band + 0.18 * patchy;
	// Grey runs from the brow down the bridge of the nose
	float bridge = smoothstep(-0.007, 0.004, at.y - 0.520 + (-at.z - 0.370) * 0.27) * smoothstep(0.30, 0.38, -at.z);
	c *= 1.0 - 0.48 * bridge;
	// A tawny breath behind the ears and down the flank
	c = mix(c, c * vec3(1.22, 1.0, 0.76), smoothstep(0.45, 0.70, patchy) * 0.55);
}
#include "fur.gdshaderinc"
