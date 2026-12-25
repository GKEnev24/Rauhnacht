// A carved mask: limewood under old lacquer. The knife's cuts still show, the paint has crackled, and it is worn bare where hands take hold.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metal = 0.0;
uniform float rough = 0.75;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = vec2(at.x * 1.2 + at.z * 0.5, at.y + at.z * 0.3);
	float fine = clamp(1.6 - length(VERTEX) * 0.30, 0.0, 1.0);
	vec3 c = texture(albedo_tex, UV).rgb * COLOR.rgb;
	// Long shallow cuts, a hand's breadth of them side by side
	float cut = (abs(fract(p.x * 34.0 + vnoise(p * 16.0) * 2.4) - 0.5) - 0.25) * fine * (1.0 - metal);
	float crack = pow(1.0 - abs(fbm(p * 46.0) * 2.0 - 1.0), 14.0) * fine * (1.0 - metal);
	float worn = smoothstep(0.60, 0.78, fbm(p * 9.0 + 3.0)) * (1.0 - metal);
	c = mix(c, c * 0.55 + vec3(0.085, 0.055, 0.030), worn * 0.55) * (1.0 - crack * 0.6);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(mix(rough * 0.62, 0.85, worn) + crack * 0.3, 0.05, 1.0);
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP.x += cut * 0.22;
	SPECULAR = 0.5;
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, at, vec2(at.x + at.z * 0.7, at.y + at.z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
