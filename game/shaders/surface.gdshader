shader_type spatial;
render_mode diffuse_burley;
// Stone, wood, plaster, scanned props: textured, with snow settling on whatever faces the sky.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform float metal = 0.0;
uniform float metal_map = 0.0;
uniform float rough = 1.0;
uniform float normal_depth = 1.0;
uniform float snow = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV *= uv_scale;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).xyz;
	nm.xy = (nm.xy * 2.0 - 1.0) * normal_depth;
	vec3 vn = normalize(NORMAL + TANGENT * nm.x + BINORMAL * nm.y);
	float macro = 0.82 + 0.36 * fbm(wpos.xz * 0.35 + wpos.y * 0.41);
	a *= macro;
	float up = (INV_VIEW_MATRIX * vec4(vn, 0.0)).y;
	float s = snow * smoothstep(0.52, 0.72, up + (fbm(wpos.xz * 2.3 + wpos.y) - 0.5) * 0.45);
	// a little frost clings to edges and rough patches
	float frost = snow * 0.22 * smoothstep(0.5, 0.8, fbm(wpos.xz * 3.1 + wpos.y * 2.7)) * smoothstep(-0.2, 0.4, up);
	s = max(s, frost);
	vec3 sn = texture(snow_n, wpos.xz * 0.5).xyz * 2.0 - 1.0;
	ALBEDO = mix(a, vec3(0.68, 0.71, 0.76), s);
	ROUGHNESS = mix(clamp(orm.g * rough, 0.04, 1.0), 0.72, s);
	METALLIC = mix(max(metal, metal_map * orm.b), 0.0, s);
	AO = mix(orm.r, 1.0, s * 0.7);
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = 0.4;
	NORMAL = normalize(mix(vn, normalize(NORMAL + (VIEW_MATRIX * vec4(sn.x, 0.0, sn.y, 0.0)).xyz * 0.35), s));
}
