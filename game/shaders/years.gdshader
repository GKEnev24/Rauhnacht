shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// The years the Saint has taken: gold dust turning round a bright heart, always running out.
#include "common.gdshaderinc"
varying vec3 at;

void vertex() { at = normalize(VERTEX); }

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float turn = atan(at.z, at.x) * 1.27 + at.y * 2.4 - TIME * 2.6;
	float sand = vnoise(vec2(turn * 4.0, at.y * 9.0)) * vnoise(vec2(turn * 11.0 + 5.0, at.y * 21.0 + TIME * 5.0));
	float bands = smoothstep(0.20, 0.60, sand);
	ALBEDO = vec3(1.0, 0.72, 0.30) * bands * 2.2 * smoothstep(0.0, 0.4, face) + vec3(1.0, 0.86, 0.58) * pow(face, 5.0) * 3.0 + vec3(1.0, 0.55, 0.15) * pow(1.0 - face, 3.0) * smoothstep(0.0, 0.15, face);
}
