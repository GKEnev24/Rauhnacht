// What looks out through a mask: a coal somebody is breathing on, never quite still.
#include "common.gdshaderinc"
uniform vec3 glow : source_color = vec3(1.0, 0.33, 0.06);
varying flat float when;

void vertex() { when = fract(dot(NODE_POSITION_WORLD, vec3(0.013, 0.0, 0.017))) * 50.0; }

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float breath = 0.80 + 0.20 * sin(TIME * 1.9 + when) + 0.16 * (vnoise(vec2(TIME * 7.0 + when, 1.0)) - 0.5);
	ALBEDO = mix(glow * 2.2, mix(glow, vec3(1.0, 0.80, 0.45), 0.55) * 9.0, pow(face, 3.0)) * breath;
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = vec3(0.0);
		float rough_ = 1.0;
		own(c_, rough_, slope_, fire_, vec3(UV, 0.0), vec2(vec3(UV, 0.0).x + vec3(UV, 0.0).z * 0.7, vec3(UV, 0.0).y + vec3(UV, 0.0).z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_ + fire_, vec3(0.0));
	}
}
