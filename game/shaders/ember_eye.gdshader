shader_type spatial;
render_mode unshaded, shadows_disabled;
// What looks out through a mask: a coal somebody is breathing on, never quite still.
#include "common.gdshaderinc"
uniform vec3 glow : source_color = vec3(1.0, 0.33, 0.06);
varying flat float own;

void vertex() { own = fract(dot(NODE_POSITION_WORLD, vec3(0.013, 0.0, 0.017))) * 50.0; }

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float breath = 0.80 + 0.20 * sin(TIME * 1.9 + own) + 0.16 * (vnoise(vec2(TIME * 7.0 + own, 1.0)) - 0.5);
	ALBEDO = mix(glow * 2.2, mix(glow, vec3(1.0, 0.80, 0.45), 0.55) * 9.0, pow(face, 3.0)) * breath;
}
