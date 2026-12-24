shader_type spatial;
// A gaming board: old planks with lines and signs cut into them, soot rubbed into the cuts, colour left where no hand reaches,
// wax and spilt beer round the edge.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_tex : filter_linear_mipmap_anisotropic, repeat_disable; // red: how deep it is cut, green: what was painted red, blue: gold
uniform float wide = 0.5;
varying vec3 at;
varying vec3 way;

void vertex() { at = VERTEX; way = NORMAL; }

void fragment() {
	vec2 p = at.xz / wide + 0.5;
	float top = step(0.9, way.y);
	vec2 w = top > 0.5 ? at.xz * 2.6 : vec2(at.x + at.z, at.y) * 2.6;
	vec3 wood = texture(albedo_tex, w).rgb;
	vec3 n = texture(normal_tex, w).xyz * 2.0 - 1.0;
	vec3 cut = texture(cut_tex, p).rgb * top;
	vec2 e = vec2(1.5 / 1024.0, 0.0);
	vec2 slope = vec2(texture(cut_tex, p + e.xy).r - texture(cut_tex, p - e.xy).r, texture(cut_tex, p + e.yx).r - texture(cut_tex, p - e.yx).r) * top;
	float handled = smoothstep(0.62, 0.30, fbm(p * 6.0));
	vec3 c = wood * vec3(1.25, 1.0, 0.78) * (0.75 + 0.5 * fbm(p * 3.0 + 4.0));
	c = mix(c, vec3(0.24, 0.035, 0.022) * (0.6 + wood.r), cut.g * (0.35 + 0.5 * handled));
	c = mix(c, vec3(0.42, 0.27, 0.07) * (0.6 + wood.r), cut.b * (0.35 + 0.5 * handled));
	c = mix(c, vec3(0.018, 0.013, 0.010), cut.r * 0.88);
	float ring = smoothstep(0.012, 0.004, abs(length(p - vec2(0.90, 0.12)) - 0.075)) * step(0.4, vnoise(p * 30.0));
	c *= 1.0 - 0.45 * ring * top;
	float edge = smoothstep(0.0, 0.025, min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y)));
	c *= mix(0.55, 1.0, edge);
	ALBEDO = c;
	ROUGHNESS = mix(0.46, 0.72, handled) + cut.r * 0.2;
	SPECULAR = 0.4;
	vec3 bump = vec3(n.x * 0.35 + slope.x * 1.6, 0.0, -n.y * 0.35 + slope.y * 1.6) * top;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	AO = 1.0 - cut.r * 0.5;
}
