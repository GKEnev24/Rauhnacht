shader_type spatial;
#include "common.gdshaderinc"

uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D packed_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D packed_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 origin;
uniform float size;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = VERTEX;
	wnrm = NORMAL;
}

void fragment() {
	vec4 g = texture(ground, (wpos.xz - origin + 0.5) / (size + 1.0));
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float dist = length(VERTEX);
	float n = fbm(wpos.xz * 0.35);
	float path = smoothstep(0.25, 0.75, g.r + (vnoise(wpos.xz * 1.9) - 0.5) * 0.55);

	vec3 snow = mix(vec3(0.68, 0.76, 0.90), vec3(0.85, 0.89, 0.96), n);
	snow = mix(snow, snow * vec3(0.62, 0.70, 0.76), g.b * 0.65); // needles and shade under the trees
	vec4 pk = texture(packed_a, wpos.xz * 0.38);
	vec3 col = mix(snow, pk.rgb * vec3(0.74, 0.76, 0.84), path);
	float rough = mix(0.8, pk.a, path);
	vec3 nrm = mix(texture(snow_n, wpos.xz * 0.22).xyz, texture(packed_n, wpos.xz * 0.38).xyz, path);
	float depth = mix(0.9, 1.3, path);

	// Rock faces are projected from the side so they do not stretch.
	float rk = smoothstep(0.35, 0.7, g.g + (n - 0.5) * 0.9) * smoothstep(0.86, 0.70, wnrm.y);
	if (rk > 0.01) {
		vec2 w = abs(wnrm.xz) / (abs(wnrm.x) + abs(wnrm.z) + 1e-4);
		vec4 r = texture(rock_a, wpos.zy * 0.16) * w.x + texture(rock_a, wpos.xy * 0.16) * w.y;
		vec3 rn = texture(rock_n, wpos.zy * 0.16).xyz * w.x + texture(rock_n, wpos.xy * 0.16).xyz * w.y;
		float ledge = smoothstep(0.62, 0.8, rn.y + (n - 0.5) * 0.3);
		rk *= 1.0 - ledge * 0.85;
		col = mix(col, r.rgb, rk);
		rough = mix(rough, r.a, rk);
		nrm = mix(nrm, rn, rk);
		depth = mix(depth, 1.6, rk);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = depth;
	EMISSION = vec3(1.0, 0.95, 0.85) * glints(wpos, view, dist) * (1.0 - rk) * (0.10 + 1.6 * lantern_glow(wpos));
}
