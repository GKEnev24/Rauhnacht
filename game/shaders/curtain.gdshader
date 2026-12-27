shader_type spatial;
// Ice that has grown down the rock beside a fall: blue in its thickness, milky where air was shut in, ribbed by the water that made it.
#include "common.gdshaderinc"
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float across = wpos.x * 0.92 - wpos.z * 0.38;
	float rib = vnoise(vec2(across * 9.0, wpos.y * 0.7)), drip = vnoise(vec2(across * 26.0, wpos.y * 2.3)), knob = vnoise(vec2(across * 3.0, wpos.y * 3.1));
	vec3 across_ = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	NORMAL = normalize(NORMAL + across_ * ((rib - 0.5) * 0.9 + (drip - 0.5) * 0.7) + (VIEW_MATRIX * vec4(0.0, knob - 0.5, 0.0, 0.0)).xyz * 0.7);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float milk = smoothstep(0.38, 0.72, rib * 0.45 + knob * 0.35 + drip * 0.2);
	ALBEDO = mix(vec3(0.17, 0.34, 0.42), vec3(0.68, 0.76, 0.81), milk * 0.75 + 0.25 * pow(1.0 - face, 2.0));
	ROUGHNESS = mix(0.10, 0.38, milk);
	SPECULAR = 0.55;
	BACKLIGHT = vec3(0.16, 0.30, 0.36);
	RIM = 0.25;
	RIM_TINT = 0.4;
}
