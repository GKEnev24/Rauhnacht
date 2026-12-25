// Bone and horn: yellowed and porous, dirt in every hollow, and light that sinks in a little before it comes back.
#include "common.gdshaderinc"
uniform vec3 tint = vec3(0.72, 0.64, 0.48);
uniform float horn = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = vec2(at.x + at.z * 0.7, at.y + at.z * 0.4);
	float broad = fbm(p * 14.0), fine = clamp(1.4 - length(VERTEX) * 0.22, 0.0, 1.0);
	float pores = smoothstep(0.62, 0.85, vnoise(p * 190.0)) * fine * (1.0 - horn);
	float grain = (vnoise(vec2(p.x * 150.0, p.y * 9.0)) - 0.5) * horn;
	float dirt = smoothstep(0.62, 0.30, broad);
	vec3 c = tint * vec3(0.44, 0.40, 0.33) * (0.72 + 0.50 * broad) * (1.0 + grain * 0.7);
	ALBEDO = clamp(mix(c, c * vec3(0.42, 0.35, 0.27), clamp(dirt * 0.65 + pores * 0.6, 0.0, 1.0)), vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.68, 0.36, horn) + dirt * 0.2;
	SPECULAR = 0.4;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(broad - 0.5, vnoise(p * 60.0) - 0.5, 0.5 - broad, 0.0)).xyz * 0.22);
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

void light() {
	float d = dot(NORMAL, LIGHT), wrap = 0.22 * (1.0 - horn);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(vec3(max(d, 0.0)), vec3(clamp((d + wrap) / (1.0 + wrap), 0.0, 1.0)) * vec3(1.05, 0.98, 0.88), 0.8) * 0.318;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), mix(18.0, 60.0, horn)) * mix(0.03, 0.14, horn) * step(0.0, d);
}
