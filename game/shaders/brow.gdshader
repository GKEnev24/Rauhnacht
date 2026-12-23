shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_never, shadows_disabled;
// Eyebrows and lashes: single hairs, far thinner than a pixel, so they blend softly into the skin instead of being cut out.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float strength = 0.8;

void fragment() {
	float a = texture(albedo_tex, UV).a;
	// neighbours along the brow fill the gaps with a soft shadow of hair
	vec2 d = vec2(4.0) / vec2(textureSize(albedo_tex, 0));
	float soft = 0.25 * (textureLod(albedo_tex, UV + vec2(d.x, d.y), 2.5).a + textureLod(albedo_tex, UV + vec2(-d.x, d.y), 2.5).a + textureLod(albedo_tex, UV - vec2(d.x, d.y), 2.5).a + textureLod(albedo_tex, UV + vec2(d.x, -d.y), 2.5).a);
	ALPHA = clamp(max(a * 0.85, soft * 1.7), 0.0, 1.0) * strength;
	ALBEDO = min(texture(albedo_tex, UV).rgb * 0.55, vec3(0.20));
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
