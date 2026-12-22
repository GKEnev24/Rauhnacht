shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Fir boughs near, middle and far: snow on top, wind, soft light through the needles.
#include "common.gdshaderinc"
global uniform float wind_strength;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cut = 0.42;
uniform float sway = 1.0;
uniform float snow = 1.0;
varying vec3 wpos;
varying float seed;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = fract(root.x * 0.137 + root.z * 0.311);
	float t = TIME * (0.9 + wind_strength);
	float bend = (sin(t * 0.8 + root.x * 0.05 + root.z * 0.04) * 0.5 + 0.7) * wind_strength * VERTEX.y * VERTEX.y * 0.0011;
	float flutter = sin(t * 3.1 + wpos.x * 1.7 + wpos.z * 1.3 + VERTEX.y) * 0.035 * wind_strength * COLOR.r;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(bend + flutter, flutter * 0.6, bend * 0.3)) * sway;
}

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	// keep far boughs from thinning out in the mipmaps
	float lod = textureQueryLod(albedo_tex, UV).x;
	ALPHA = a.a * (1.0 + max(lod, 0.0) * 0.28);
	// boughs dissolve in front of the lens
	ALPHA *= step(hash12(floor(FRAGCOORD.xy)) * 0.9 + 0.05, smoothstep(0.8, 3.4, length(VERTEX)) + 0.02);
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 vn = NORMAL;
	vec3 up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz;
	vec3 c = a.rgb * mix(vec3(0.34, 0.42, 0.40), vec3(0.46, 0.50, 0.40), seed) * mix(0.35, 1.0, COLOR.r);
	float s = snow * smoothstep(0.30, 0.62, up.y * 0.75 + (fbm(wpos.xz * 1.6 + wpos.y * 1.9 + seed * 9.0) - 0.5) * 0.9 + (a.g - 0.25) * 0.8);
	ALBEDO = mix(c, vec3(0.74, 0.79, 0.86), s * 0.86);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.5;
	AO = mix(0.45, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.5;
	NORMAL = normalize(vn);
}
