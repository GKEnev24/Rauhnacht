shader_type spatial;
render_mode diffuse_burley;
// Wet eyes: muted iris, a white that is not white, shade under the lid.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	float g = dot(a, vec3(0.3, 0.55, 0.15));
	a = mix(vec3(g), a, 0.48);
	a = mix(a, a * vec3(0.80, 0.72, 0.68), smoothstep(0.25, 0.7, g));
	ALBEDO = a * 0.85;
	ROUGHNESS = 0.07;
	SPECULAR = 0.6;
	SSS_STRENGTH = 0.1;
}
