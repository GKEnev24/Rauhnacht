shader_type spatial;
// The frozen lake: dark cracked ice, wind-blown snow, and the holes Perchta tears in it.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cracks[12]; // x, z, radius, age
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 w = wpos.xz;
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	// a second crack layer below the surface gives the ice depth
	vec2 deep = w - view.xz / max(view.y, 0.15) * 0.35;
	vec3 a = texture(albedo_tex, w * 0.075).rgb, b = texture(albedo_tex, deep * 0.12 + 0.4).rgb;
	vec3 col = a * 0.42 + b * b * 0.30;
	float dust = smoothstep(0.47, 0.66, fbm(w * 0.055) * 0.75 + fbm(w * 0.6) * 0.27);
	float hole = 0.0, rim = 0.0;
	for (int i = 0; i < 12; i++) {
		if (cracks[i].z <= 0.0) continue;
		float d = distance(w, cracks[i].xy) + (fbm(w * 1.3) - 0.5) * 2.0 - cracks[i].z;
		hole = max(hole, smoothstep(0.1, -0.1, d) * cracks[i].w);
		rim = max(rim, smoothstep(1.3, 0.0, abs(d)));
	}
	col = mix(col, vec3(0.72, 0.78, 0.86), dust * 0.85);
	col = mix(col, vec3(0.75, 0.86, 0.95), rim * 0.6);
	col = mix(col, vec3(0.006, 0.012, 0.02), hole);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.22, 0.72, dust), 0.03, hole);
	SPECULAR = 0.35;
	vec3 n = texture(normal_tex, w * 0.075).xyz * 2.0 - 1.0;
	vec3 sn = texture(snow_n, w * 0.4).xyz * 2.0 - 1.0;
	vec2 wave = vec2(sin(w.x * 3.0 + TIME * 1.4), cos(w.y * 3.4 + TIME)) * 0.04;
	vec2 o = mix(mix(n.xy * 0.28, sn.xy * 0.5, dust), wave, hole);
	NORMAL = normalize((VIEW_MATRIX * vec4(o.x, 1.0, o.y, 0.0)).xyz);
}
