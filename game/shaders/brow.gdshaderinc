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
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, vec3(UV, 0.0), vec2(vec3(UV, 0.0).x + vec3(UV, 0.0).z * 0.7, vec3(UV, 0.0).y + vec3(UV, 0.0).z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
