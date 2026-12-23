shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Wool, linen and leather that have been out all night: a real weave at its real size, shade in the folds and where things
// overlap, thin worn spots, wet hems, a little snow on the shoulders.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float leather = 0.0;
uniform float cut = 0.0;
uniform float snow = 0.5;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (cut > 0.0) {
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = cut;
	}
	// UV2 is the same layout in metres
	vec2 m = UV2 * mix(3.4, 2.6, leather);
	vec3 w = texture(weave_c, m).rgb;
	float thread = dot(w, vec3(0.333)) / max(dot(textureLod(weave_c, m, 9.0).rgb, vec3(0.333)), 0.02);
	vec3 big = texture(normal_tex, UV).xyz, small = texture(weave_n, m).xyz;
	NORMAL_MAP = vec3(clamp(big.xy + (small.xy - 0.5) * mix(0.85, 0.6, leather), 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 1.1;
	float wear = fbm(UV2 * 4.0);
	float fine = fbm(UV2 * 23.0 + 5.0);
	float shade = COLOR.r;
	vec3 c = t.rgb * mix(1.0, thread, mix(0.75, 0.55, leather));
	c *= 0.72 + 0.56 * wear;
	// rubbed pale where it is thin, greasy and dark where it is handled
	c = mix(c, vec3(dot(c, vec3(0.34))) * 1.35, 0.30 * smoothstep(0.52, 0.78, fine) * smoothstep(0.4, 0.7, wear));
	c *= mix(0.42, 1.0, shade);
	float wet = smoothstep(0.42, 0.05, at.y + (wear - 0.5) * 0.35);
	c *= mix(1.0, 0.55, wet);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float s = snow * smoothstep(0.70, 0.98, up + (fine - 0.5) * 0.7) * smoothstep(1.0, 1.3, at.y) * smoothstep(0.35, 0.8, shade);
	ALBEDO = mix(c, vec3(0.70, 0.75, 0.82), clamp(s, 0.0, 0.7));
	ROUGHNESS = mix(mix(0.95, 0.48 + 0.34 * fine, leather), 0.50, wet * 0.5);
	SPECULAR = mix(0.16, 0.45, leather);
	RIM = 0.22 * (1.0 - leather) * shade;
	RIM_TINT = 0.8;
	AO = mix(0.25, 1.0, shade);
	AO_LIGHT_AFFECT = 0.45;
}
