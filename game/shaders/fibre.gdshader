shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Hair, beards and pelts: light runs along the strands, tips are paler than roots, frost settles on what faces the sky.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float fur = 0.0;
uniform float gain = 1.0;
uniform float cut = 0.36;
uniform float frost = 0.25;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	float lod = textureQueryLod(albedo_tex, UV).x;
	float a = t.a * (1.0 + max(lod, 0.0) * mix(0.10, 0.22, fur));
	// a lock of hair opens up towards its tip
	float open = (1.0 - fur) * smoothstep(0.35, 1.0, UV.y);
	a *= 1.0 - 0.72 * open * hash(floor(UV.x * 760.0) + 3.0);
	ALPHA = clamp((a - cut - 0.10 * (1.0 - fur)) / max(fwidth(a) * mix(2.2, 1.0, fur), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
	float strand = hash(floor(UV.x * 420.0)) * 0.6 + hash(floor(UV.x * 1100.0) + 7.0) * 0.4;
	vec3 vc = COLOR.rgb;
	float depth = clamp(dot(vc, vec3(0.333)), 0.0, 1.0);
	vec3 c = t.rgb * mix(vec3(1.0), vc, mix(1.0, 0.7, fur)) * gain * (1.0 + 0.56 * fur * (strand - 0.5));
	c = min(mix(vec3(dot(c, vec3(0.33))), c, mix(0.72, 0.9, fur)), vec3(0.62));
	// No two hairs share a tone, and white hair is still darker than snow
	c *= mix(0.62 + 0.76 * strand, 1.0, fur);
	c /= 1.0 + max(c - vec3(0.18), vec3(0.0)) * mix(1.9, 0.0, fur);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float ice = frost * smoothstep(0.25, 0.95, up + (strand - 0.5) * 0.7) * smoothstep(0.3, 0.9, depth);
	c = mix(c, vec3(0.62, 0.68, 0.76), ice);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.54, 0.66, fur) + (strand - 0.5) * 0.2 * fur + (1.0 - t.r / max(t.r + 0.1, 0.2)) * 0.1, 0.8, ice);
	SPECULAR = mix(0.34, 0.28, fur);
	ANISOTROPY = 0.75;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	BACKLIGHT = c * mix(0.25, 0.7, fur);
	AO = mix(0.45, 1.0, depth);
	AO_LIGHT_AFFECT = 0.4;
}
