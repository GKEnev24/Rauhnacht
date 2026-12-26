shader_type spatial;
// Resin that has run out of a wound in the bark: honey outside, deep amber within, a skin of dust, and bubbles that never got out.
#include "common.gdshaderinc"
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float cloud = fbm(at.xy * 60.0 + at.z * 40.0);
	vec3 deep = mix(vec3(0.42, 0.13, 0.015), vec3(0.88, 0.47, 0.08), edge * 0.7 + cloud * 0.5);
	float bubble = smoothstep(0.80, 0.86, vnoise(at.xy * 260.0 + at.z * 190.0));
	ALBEDO = mix(deep, vec3(0.95, 0.78, 0.45), bubble * 0.5);
	EMISSION = deep * 0.10 * (0.4 + edge);
	ROUGHNESS = mix(0.12, 0.45, cloud);
	SPECULAR = 0.65;
}
