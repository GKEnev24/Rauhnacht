// Embers in a hearth: the glow wanders through the cracks as air gets at it, and grey ash settles on what has burned out.
#include "common.gdshaderinc"
uniform sampler2D crack_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 glow : source_color = vec3(1.0, 0.22, 0.03);

void fragment() {
	float crack = texture(crack_tex, UV).r;
	float air = fbm(UV * 3.0 + vec2(TIME * 0.09, -TIME * 0.06));
	float heat = crack * smoothstep(0.22, 0.75, air + 0.12 * sin(TIME * 1.3 + UV.x * 9.0));
	float ash = smoothstep(0.55, 0.30, air) * smoothstep(0.35, 0.65, vnoise(UV * 34.0));
	ALBEDO = mix(vec3(0.03, 0.02, 0.02), vec3(0.24, 0.23, 0.22), ash);
	heat *= burn(UV, TIME);
	EMISSION = mix(glow, vec3(1.0, 0.85, 0.6), smoothstep(0.55, 1.0, heat) * 0.6) * heat * 6.5 * (1.0 - ash * 0.7);
	ROUGHNESS = 0.95;
}
