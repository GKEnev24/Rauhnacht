shader_type spatial;
// The lake. Lantern light reveals where the ice is too thin to carry anyone.
#include "common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 thin[24]; // x, z, radius
uniform int thin_count = 0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 a = texture(albedo_tex, wpos.xz * 0.085);
	vec4 b = texture(albedo_tex, wpos.zx * 0.31 + 0.3);
	vec3 col = a.rgb * 0.62 + b.rgb * 0.16;
	float weak = 0.0, rim = 0.0;
	float wob = (fbm(wpos.xz * 0.9) - 0.5) * 1.5;
	for (int i = 0; i < thin_count; i++) {
		float d = distance(wpos.xz, thin[i].xy) - thin[i].z + wob * 0.5;
		weak = max(weak, smoothstep(0.35, -0.55, d));
		rim = max(rim, smoothstep(0.35, 0.0, abs(d)));
	}
	float near = smoothstep(0.0, 0.55, lantern_glow(wpos));
	// Fracture lines
	vec2 q = wpos.xz * 1.35 + vnoise(wpos.xz * 2.0) * 0.4;
	vec2 cell = floor(q), f = fract(q);
	float d1 = 9.0, d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		float d = length(o + vec2(hash12(cell + o), hash12(cell + o + 17.0)) - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	float crack = smoothstep(0.07, 0.015, d2 - d1);
	col = mix(col, col * vec3(0.16, 0.24, 0.33), weak * (0.42 + 0.45 * near));
	col += vec3(0.65, 0.85, 0.95) * crack * weak * (0.10 + 0.9 * near);
	float dust = smoothstep(0.50, 0.72, fbm(wpos.xz * 0.16 + 4.0) + 0.12 * vnoise(wpos.xz * 3.0)) * (1.0 - weak);
	col = mix(col, vec3(0.78, 0.85, 0.94), dust * 0.75);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.12, 0.05, weak), 0.75, dust);
	SPECULAR = 0.6;
	NORMAL_MAP = texture(normal_tex, wpos.xz * 0.085).xyz;
	NORMAL_MAP_DEPTH = 0.35;
	EMISSION = vec3(0.30, 0.72, 0.95) * near * weak * (crack * 0.55 + rim * 0.10);
}
