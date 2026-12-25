// Wool, linen and leather that have been out all night: a real weave at its real size, shade in the folds and where things
// overlap, thin worn spots, wet hems, a little snow on the shoulders.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float leather = 0.0;
uniform float cut = 0.0;
uniform float snow = 0.9;
uniform float sway = 0.3; // 0 for boots and belts, 1 for skirts and robes
uniform float over = 0.0; // an apron or a shawl: worn over other cloth, and clear of it
uniform float quilted = 0.0; // stitched in upright rolls, two fingers wide
global uniform float wind_strength;
instance uniform vec3 drag = vec3(0.0);
instance uniform float settled = 0.5;
instance uniform float gore = 0.0;
varying vec3 at;
varying float free;

void vertex() {
	at = VERTEX;
	// How far the cloth stands off the body was measured when it was made: that much of it is free to move
	float loose = COLOR.a;
	free = loose;
	mat3 m = mat3(MODEL_MATRIX);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * (1.6 + 2.2 * wind_strength);
	float gust = 0.5 + 0.5 * sin(t * 0.7 + w.x * 0.8 + w.z * 0.6);
	float ripple = sin(t * 3.1 + w.y * 9.0 + w.x * 4.0) * 0.6 + sin(t * 5.3 + w.y * 15.0 - w.z * 6.0) * 0.4;
	vec3 push = vec3(0.86, 0.10, 0.35) * wind_strength * (0.035 * gust + 0.018 * ripple) + drag;
	push *= sway;
	vec3 n = normalize(m * NORMAL);
	// It may billow away from the body and slide along it, but never press into it
	float in_ = min(dot(push, n), 0.0);
	push += n * (-0.92 * in_ + (abs(ripple) * wind_strength * 0.010 + length(drag) * 0.12) * sway);
	VERTEX += inverse(m) * push * loose * loose * (1.0 + 0.25 * over) + NORMAL * over * 0.014;
}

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
	float roll = fract(UV2.x / 0.034) - 0.5;
	float across = fract(UV2.y / 0.17 + 0.5 * step(0.5, fract(UV2.x / 0.068))) - 0.5;
	NORMAL_MAP.x = clamp(NORMAL_MAP.x + roll * 0.62 * quilted, 0.0, 1.0);
	NORMAL_MAP_DEPTH = 1.1;
	float wear = fbm(UV2 * 4.0);
	float fine = fbm(UV2 * 23.0 + 5.0);
	float shade = COLOR.r;
	vec3 c = t.rgb * mix(1.0, thread, mix(0.75, 0.55, leather));
	c *= 0.72 + 0.56 * wear;
	c *= 1.0 - quilted * (0.62 * smoothstep(0.34, 0.5, abs(roll)) + 0.35 * smoothstep(0.035, 0.012, abs(across)) * smoothstep(0.5, 0.2, abs(roll)));
	float rough = mix(0.95, 0.48 + 0.34 * fine, leather), shine = mix(0.16, 0.45, leather), through = 0.0;
	vec2 bump = vec2(0.0);
	float near = clamp(1.6 + VERTEX.z * 0.35, 0.0, 1.0);
	if (VERTEX.z > -40.0) own(c, bump, rough, shine, through, UV2, at, near);
	c = max(c, vec3(0.0));
	NORMAL_MAP.xy = clamp(NORMAL_MAP.xy + bump * 0.5, 0.0, 1.0);
#ifdef THROUGH
	BACKLIGHT = c * through;
#endif
	// rubbed pale where it is thin, greasy and dark where it is handled
	c = mix(c, vec3(dot(c, vec3(0.34))) * 1.35, 0.30 * smoothstep(0.52, 0.78, fine) * smoothstep(0.4, 0.7, wear));
	// No cloth is whiter than snow
	c /= 1.0 + max(dot(c, vec3(0.333)) - 0.16, 0.0) * 4.5;
	c *= mix(0.42, 1.0, shade);
	float wet = smoothstep(0.42, 0.05, at.y + (wear - 0.5) * 0.35);
	c *= mix(1.0, 0.55, wet);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	// Blood soaks in, and dries brown
	float spot = smoothstep(0.0, 0.06, fbm(UV2 * 11.0 + 3.0) + 0.22 * (fbm(UV2 * 47.0) - 0.5) - mix(0.82, 0.59, gore)) * step(0.01, gore);
	c = mix(c, vec3(0.026, 0.0045, 0.0035) * (0.6 + 0.6 * thread), spot * 0.86);
	float dust = fbm(UV2 * 95.0) * 0.6 + thread * 0.25;
	float s = snow * settled * (0.25 + 0.75 * smoothstep(0.38, 0.72, dust)) * smoothstep(0.94 - 0.24 * settled, 1.12, up + (fine - 0.5) * 0.7) * smoothstep(1.0, 1.3, at.y) * smoothstep(0.35, 0.8, shade) * (1.0 - free);
	ALBEDO = mix(c, vec3(0.70, 0.75, 0.82), clamp(s, 0.0, 0.55));
	ROUGHNESS = mix(clamp(rough, 0.05, 1.0), 0.42, max(wet * 0.5, spot * 0.6));
	SPECULAR = shine;
	RIM = 0.22 * (1.0 - leather) * shade * (1.0 - spot);
	RIM_TINT = 0.8;
	AO = mix(0.25, 1.0, shade);
	AO_LIGHT_AFFECT = 0.45;
}
