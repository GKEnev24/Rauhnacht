shader_type spatial;
render_mode cull_disabled;
// The petals of a Christmas rose: white, green at the throat, pink where they age, and thin enough for the sky to come through.
#include "common.gdshaderinc"
varying vec2 where_;

void vertex() {
	where_ = UV;
	VERTEX.y += sin(TIME * 1.7 + MODEL_MATRIX[3].x * 3.0) * 0.004 * UV.y;
}

void fragment() {
	float out_ = where_.y;
	float vein = abs(fract(where_.x * 7.0 + vnoise(where_ * 6.0) * 0.4) - 0.5);
	vec3 c = mix(vec3(0.42, 0.55, 0.24), vec3(0.88, 0.87, 0.82), smoothstep(0.04, 0.34, out_));
	c = mix(c, vec3(0.80, 0.55, 0.60), smoothstep(0.72, 1.0, out_) * 0.45);
	c *= 0.90 + 0.10 * smoothstep(0.02, 0.16, vein);
	ALBEDO = c;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.45;
}
