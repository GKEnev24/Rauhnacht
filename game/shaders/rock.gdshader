shader_type spatial;
// Cave walls: rock projected from three sides, wet and dark, with ice or silver veins.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 floor_tint : source_color = vec4(1.0);
uniform float scale = 0.22;
uniform float rough = 0.9;
uniform float deep = 0.0; // 1 for glacier ice: light sinks in and comes out blue, layer upon layer
uniform vec4 glow : source_color = vec4(0.0);
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(normalize(wn)), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 ux = wpos.zy * scale, uy = wpos.xz * scale, uz = wpos.xy * scale;
	vec3 a = texture(albedo_tex, ux).rgb * w.x + texture(albedo_tex, uy).rgb * w.y + texture(albedo_tex, uz).rgb * w.z;
	vec3 o = texture(orm_tex, ux).rgb * w.x + texture(orm_tex, uy).rgb * w.y + texture(orm_tex, uz).rgb * w.z;
	vec3 nx = texture(normal_tex, ux).xyz * 2.0 - 1.0, ny = texture(normal_tex, uy).xyz * 2.0 - 1.0, nz = texture(normal_tex, uz).xyz * 2.0 - 1.0;
	vec3 n = normalize(vec3(nx.xy * 0.9 + wn.zy, wn.x).zyx * w.x + vec3(ny.xy * 0.9 + wn.xz, wn.y).xzy * w.y + vec3(nz.xy * 0.9 + wn.xy, wn.z) * w.z);
	a *= tint.rgb * (0.7 + 0.6 * fbm(wpos.xz * 0.21 + wpos.y * 0.3));
	if (deep > 0.0) {
		float g = dot(a, vec3(0.333));
		// Old ice lies in bands, clear and cloudy by turns
		float band = fbm(vec2(wpos.y * 1.5 + fbm(wpos.xz * 0.22) * 3.5, (wpos.x + wpos.z) * 0.07));
		vec3 clear = vec3(0.030, 0.105, 0.165), milky = vec3(0.30, 0.40, 0.48);
		a = mix(clear, milky, smoothstep(0.32, 0.70, band)) * (0.55 + 0.9 * smoothstep(0.08, 0.6, g));
		n = normalize(mix(normalize(wn), n, 0.55));
		BACKLIGHT = vec3(0.04, 0.14, 0.20);
	}
	float fl = smoothstep(0.72, 0.9, wn.y);
	a = mix(a, texture(floor_tex, wpos.xz * 0.33).rgb * floor_tint.rgb, fl * 0.85);
	ALBEDO = a;
	ROUGHNESS = clamp(o.g * rough, 0.05, 1.0);
	ROUGHNESS = max(ROUGHNESS, 0.42 * deep);
	SPECULAR = mix(0.5, 0.3, deep);
	AO = o.r;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float vein = smoothstep(0.035, 0.0, abs(fbm(wpos.xz * 0.35 + wpos.y * 0.5) - 0.5)) * (1.0 - fl);
	EMISSION = glow.rgb * (vein * 0.9 + 0.035);
}
