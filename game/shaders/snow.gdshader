shader_type spatial;
// Settled snow on roofs, drifts and props.
#include "common.gdshaderinc"

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float dist = length(VERTEX);
	ALBEDO = mix(vec3(0.70, 0.78, 0.92), vec3(0.86, 0.90, 0.97), smoothstep(-0.2, 0.9, wnrm.y));
	ROUGHNESS = 0.78;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(normal_tex, wpos.xz * 0.45 + wpos.y * 0.3).xyz;
	NORMAL_MAP_DEPTH = 0.8;
	EMISSION = vec3(1.0, 0.95, 0.85) * glints(wpos, view, dist) * (0.10 + 1.6 * lantern_glow(wpos));
	SSS_STRENGTH = 0.12;
}
