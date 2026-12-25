// Forged and ground steel: the light is drawn out across the marks of the whetstone, with darker scale and pits further from the edge.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float uv_scale = 1.0;
uniform float dark = 0.0; // 1 for black steel, left as it came from the fire
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec3 c = texture(albedo_tex, UV * uv_scale).rgb;
	float fine = clamp(1.5 - length(VERTEX) * 0.25, 0.0, 1.0);
	float stone = (vnoise(vec2(at.y * 900.0, (at.x + at.z) * 24.0)) - 0.5) * fine;
	float scale_ = smoothstep(0.48, 0.72, fbm(vec2(at.y, at.z + at.x) * 26.0));
	float pit = smoothstep(0.80, 0.90, vnoise(vec2(at.y, at.z + at.x) * 210.0)) * fine;
	ALBEDO = clamp(c * tint * (1.0 + stone * 0.30) * (1.0 - scale_ * mix(0.18, 0.40, dark)) * (1.0 - pit * 0.5), vec3(0.0), vec3(1.0));
	// It mirrors more snow and timber than the bare sky it is given
	ALBEDO *= vec3(1.04, 0.95, 0.80);
	METALLIC = 0.58 - pit * 0.4;
	ROUGHNESS = clamp(mix(0.24, 0.42, dark) + texture(orm_tex, UV * uv_scale).g * 0.18 + scale_ * 0.18 + stone * 0.16 + pit * 0.3, 0.08, 1.0);
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, stone * 0.12, 0.0, 0.0)).xyz);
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
