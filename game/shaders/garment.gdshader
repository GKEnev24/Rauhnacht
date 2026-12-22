shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Wool, linen and leather that have been out all night: a soft nap at the edges, wet hems, snow on the shoulders.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 q = texture(normal_tex, UV).xy + (texture(weave_n, UV * mix(18.0, 7.0, leather)).xy - 0.5) * 0.55;
	NORMAL_MAP = vec3(clamp(q, 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 1.15;
	float wear = fbm(at.xz * 5.0 + at.y * 6.0);
	vec3 c = t.rgb * (0.78 + 0.44 * wear);
	float wet = smoothstep(0.42, 0.05, at.y + (wear - 0.5) * 0.35);
	c *= mix(1.0, 0.58, wet);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float s = snow * smoothstep(0.62, 0.95, up + (wear - 0.5) * 0.8) * smoothstep(0.5, 1.2, at.y) + snow * 0.55 * smoothstep(0.62, 0.75, fbm(at.xz * 21.0 + at.y * 17.0)) * smoothstep(0.35, 0.1, at.y);
	ALBEDO = mix(c, vec3(0.72, 0.77, 0.84), clamp(s, 0.0, 0.85));
	ROUGHNESS = mix(mix(0.92, 0.55 + 0.25 * wear, leather), 0.42, wet * 0.6);
	SPECULAR = mix(0.2, 0.45, leather);
	RIM = 0.30 * (1.0 - leather);
	RIM_TINT = 0.7;
}
