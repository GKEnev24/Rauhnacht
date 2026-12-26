shader_type spatial;
render_mode diffuse_burley;
// Living skin in the cold. The photograph gives the broad colour; what is seen close (pores, creases, lip lines, veins, freckles,
// stubble) comes from maps painted in millimetres on the common head by tools/make_face.py.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D face_fine : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D face_age : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D face_tone : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cold = 1.0;
uniform float grime = 0.0;
uniform float age = 0.5;
uniform float freckles = 0.4;
uniform float stubble = 0.0;

float spot(vec2 p, vec2 c, vec2 r) { p = (p - c) / r; return exp(-dot(p, p)); }

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec2 f = (UV - vec2(0.70, 0.335)) / vec2(0.30, 0.36);
	float face = smoothstep(0.0, 0.06, f.x) * smoothstep(0.0, 0.03, f.y) * smoothstep(1.0, 0.97, f.y);
	vec3 fine = mix(vec3(0.5), texture(face_fine, f).rgb, face);
	vec3 crease = mix(vec3(0.5), texture(face_age, f).rgb, face);
	vec3 tone = mix(vec3(0.45, 0.45, 0.0), texture(face_tone, f).rgb, face);
	vec3 p1 = texture(pores, UV * 38.0).rgb;
	float lips = spot(UV, vec2(0.910, 0.515), vec2(0.013, 0.022));
	float lids = spot(UV, vec2(0.838, 0.482), vec2(0.014, 0.020)) + spot(UV, vec2(0.838, 0.554), vec2(0.014, 0.020));
	// The photographs are smeared; their broad tones are kept and the rest is painted anew
	a = mix(a, textureLod(albedo_tex, UV, 4.5).rgb, face * 0.62 * (1.0 - clamp(lips + lids, 0.0, 1.0)));
	float flush = spot(UV, vec2(0.872, 0.515), vec2(0.022, 0.014)) * 1.1 + spot(UV, vec2(0.873, 0.462), vec2(0.026, 0.024)) * 0.75 + spot(UV, vec2(0.873, 0.568), vec2(0.026, 0.024)) * 0.75
		+ spot(UV, vec2(0.845, 0.375), vec2(0.035, 0.03)) * 0.9 + spot(UV, vec2(0.845, 0.655), vec2(0.035, 0.03)) * 0.9 + (1.0 - face) * 0.25;
	a = mix(a, a * vec3(1.08, 0.74, 0.70), clamp(flush * cold, 0.0, 1.0) * 0.55);
	a *= 1.0 + (tone.r - 0.45) * vec3(0.30, -0.62, -0.55) * (0.4 + 0.6 * cold);
	a *= 1.0 - max(tone.g - 0.45, 0.0) * vec3(0.55, 0.90, 1.15) * freckles;
	a = mix(a, a * vec3(0.30, 0.30, 0.34), clamp(tone.b * 1.5, 0.0, 1.0) * stubble);
	// Lips in the cold are nearer to the skin than to paint
	a = mix(a, vec3(dot(a, vec3(0.33))) * vec3(1.12, 0.90, 0.86), clamp(lips, 0.0, 1.0) * 0.45);
	// Baked into the points: shade where the skin meets cloth, and the roots of hair and beard
	a = mix(vec3(dot(a, vec3(0.33))), a, COLOR.a) * COLOR.rgb;
	float shade = mix(0.6, clamp(dot(COLOR.rgb, vec3(0.4)) * 1.1, 0.0, 1.0), COLOR.a);
	a = mix(a, a * vec3(0.42, 0.36, 0.31), grime * smoothstep(0.35, 0.75, texture(pores, UV * 2.3).b));
	float pit = clamp(1.0 + (fine.b - 0.5) * 0.9 + (crease.b - 0.5) * 1.1 * age, 0.35, 1.25);
	a *= mix(vec3(1.0), vec3(pit, pit * mix(1.0, pit, 0.35), pit * mix(1.0, pit, 0.45)), 0.75);
	vec2 n = (fine.xy - 0.5) * 1.5 + (crease.xy - 0.5) * 1.5 * age + (p1.xy - 0.5) * mix(0.30, 0.0, face);
	NORMAL_MAP = vec3(clamp(n + 0.5, 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ALBEDO = a * 0.68;
	float oil = spot(UV, vec2(0.868, 0.515), vec2(0.03, 0.02)) + spot(UV, vec2(0.80, 0.515), vec2(0.03, 0.05)) * 0.6;
	ROUGHNESS = clamp(0.53 - oil * 0.12 - lips * 0.16 - lids * 0.08 + (0.5 - fine.b) * 0.5 + (tone.r - 0.45) * 0.2 + grime * 0.15, 0.25, 1.0);
	ROUGHNESS = mix(1.0, ROUGHNESS, COLOR.a); // the scalp under the hair does not shine
	SPECULAR = 0.42 * COLOR.a * mix(0.4, 1.0, shade) * clamp(pit, 0.4, 1.1);
	// Light that goes in on one side and comes out red round the corner. Done here and not on the screen: a single material with
	// SSS_STRENGTH makes the engine compile every shader of the game twice, three gigabytes of memory for one soft shadow
	BACKLIGHT = a * vec3(0.10, 0.034, 0.022) * shade;
	AO = mix(0.35, 1.0, shade) * min(pit, 1.0);
	AO_LIGHT_AFFECT = 0.35;
}
