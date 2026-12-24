shader_type spatial;
// A dark window: hand-blown panes that never lie quite flat, so each mirrors another bit of sky, with frost grown on the inside.
#include "common.gdshaderinc"
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = vec2(wpos.x + wpos.z, wpos.y);
	vec2 bow = vec2(vnoise(p * 5.0), vnoise(p * 5.0 + 31.0)) - 0.5;
	float fern = pow(1.0 - abs(fbm(p * 7.0) * 2.0 - 1.0), 4.0) * 0.6 + pow(1.0 - abs(fbm(p * 23.0 + 4.0) * 2.0 - 1.0), 3.0) * 0.4;
	float frost = smoothstep(0.42, 0.75, fbm(p * 1.9 + 11.0) + fern * 0.25) * fern;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bow.x, bow.y, -bow.x, 0.0)).xyz * 0.16);
	ALBEDO = mix(vec3(0.012, 0.014, 0.020), vec3(0.42, 0.50, 0.58), frost * 0.75);
	ROUGHNESS = mix(0.06, 0.75, frost);
	SPECULAR = 0.6;
}
