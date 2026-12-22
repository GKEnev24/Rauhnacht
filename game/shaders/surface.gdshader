shader_type spatial;
// Textured world surface. Snow settles on whatever faces the sky.
#include "common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_gain = 0.0; // 0 keeps the texture's own colour
uniform float uv_scale = 1.0;
uniform float normal_depth = 1.0;
uniform float snow_amount = 1.0;
uniform float sway = 0.0;

varying vec3 wpos;
varying vec3 wnrm;
varying float shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float h = max(wpos.y - origin.y, 0.0);
		float t = TIME * (0.9 + wind_strength * 1.6) + dot(origin.xz, vec2(0.13, 0.17));
		float bend = (sin(t) + 0.5 * sin(t * 2.3 + 1.0)) * h * h * 0.0016 + sin(t * 3.7 + wpos.x * 1.7 + wpos.y * 2.0) * 0.018 * min(h, 1.0);
		vec3 push = vec3(bend + h * h * 0.0011 * wind_strength, 0.0, bend * 0.6) * sway * (0.35 + wind_strength);
		wpos += push;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
		// Darker towards the trunk: cheap depth for dense foliage
		shade = clamp(length(wpos.xz - origin.xz) / (0.6 + 0.22 * max(9.0 - h, 0.0)), 0.0, 1.0);
	} else {
		shade = 1.0;
	}
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (sway > 0.0) {
		// Branches melt away in front of the lens instead of filling it.
		float d = distance(wpos, CAMERA_POSITION_WORLD);
		if (hash12(floor(FRAGCOORD.xy)) > smoothstep(1.1, 3.9, d)) discard;
	}
	vec2 uv = UV * uv_scale;
	vec4 a = texture(albedo_tex, uv);
	vec3 col = a.rgb;
	if (tint_gain > 0.0) {
		col = tint * dot(a.rgb, vec3(0.2126, 0.7152, 0.0722)) * tint_gain;
	}
	col *= mix(0.35, 1.0, shade);
	vec3 up = wnrm * (FRONT_FACING ? 1.0 : -1.0);
	float n = vnoise(wpos.xz * 2.3) * 0.6 + vnoise(wpos.xz * 11.0 + wpos.y * 5.0) * 0.4;
	float snow = smoothstep(0.52, 0.80, up.y + (n - 0.5) * 0.62) * snow_amount;
	ALBEDO = mix(col, vec3(0.80, 0.86, 0.95), snow);
	ROUGHNESS = mix(a.a, 0.82, snow);
	SPECULAR = mix(0.4, 0.3, snow);
	NORMAL_MAP = texture(normal_tex, uv).xyz;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - snow * 0.75);
}
