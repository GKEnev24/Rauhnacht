shader_type spatial;
// Teeth: enamel over something yellower, wet, darker towards the gums and the back of the mouth.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// The light does not know how small and shut in a mouth is
	ALBEDO = c * vec3(0.56, 0.53, 0.48) * mix(0.55, 1.0, face);
	ROUGHNESS = 0.24;
	SPECULAR = 0.28;
	BACKLIGHT = vec3(0.05, 0.035, 0.025);
}
