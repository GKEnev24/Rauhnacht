shader_type spatial;
render_mode sss_mode_skin, diffuse_burley;
// Living skin in the cold: pores, creases taken from the photograph, a flush on nose, cheeks, ears and knuckles.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cold = 1.0;
uniform float grime = 0.0;
uniform float age = 1.0;

float spot(vec2 p, vec2 c, vec2 r) { p = (p - c) / r; return exp(-dot(p, p)); }

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 p1 = texture(pores, UV * 38.0).rgb;
	float face = smoothstep(0.62, 0.70, UV.x) * smoothstep(0.95, 0.90, UV.y);
	// Every body shares one layout, so the parts of the face are always in the same place
	float flush = spot(UV, vec2(0.872, 0.515), vec2(0.022, 0.014)) * 1.1 + spot(UV, vec2(0.873, 0.462), vec2(0.026, 0.024)) * 0.75 + spot(UV, vec2(0.873, 0.568), vec2(0.026, 0.024)) * 0.75
		+ spot(UV, vec2(0.845, 0.375), vec2(0.035, 0.03)) * 0.9 + spot(UV, vec2(0.845, 0.655), vec2(0.035, 0.03)) * 0.9 + (1.0 - face) * 0.25;
	float lips = spot(UV, vec2(0.910, 0.515), vec2(0.013, 0.022));
	flush *= cold;
	a = mix(a, a * vec3(1.10, 0.74, 0.72), clamp(flush, 0.0, 1.0) * 0.55);
	// Baked into the points: shade where the skin meets cloth, and the roots of hair and beard
	a = mix(vec3(dot(a, vec3(0.33))), a, COLOR.a) * COLOR.rgb;
	float shade = mix(0.6, clamp(dot(COLOR.rgb, vec3(0.4)) * 1.1, 0.0, 1.0), COLOR.a);
	a = mix(a, a * vec3(0.42, 0.36, 0.31), grime * smoothstep(0.35, 0.75, texture(pores, UV * 2.3).b));
	// Only the finest structure of the skin is relief; what the photograph shows is colour and stays colour
	vec3 p3 = texture(pores, UV * 74.0 + 0.37).rgb;
	vec2 n = ((p1.xy - 0.5) * 0.17 + (p3.xy - 0.5) * 0.12) * age;
	NORMAL_MAP = vec3(clamp(n + 0.5, 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 1.25;
	ALBEDO = a * 0.80;
	float oil = spot(UV, vec2(0.868, 0.515), vec2(0.03, 0.02)) + spot(UV, vec2(0.80, 0.515), vec2(0.03, 0.05)) * 0.6;
	ROUGHNESS = clamp(0.56 - oil * 0.15 - lips * 0.20 + (p1.b - 0.5) * 0.18 + grime * 0.15, 0.2, 1.0);
	SPECULAR = 0.40 * mix(0.4, 1.0, shade);
	SSS_STRENGTH = 0.34;
	AO = mix(0.86, 1.0, p1.b) * mix(0.35, 1.0, shade);
	AO_LIGHT_AFFECT = 0.35;
}
