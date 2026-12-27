shader_type spatial;
// The frozen lake: dark cracked ice, wind-blown snow, and the holes Perchta tears in it.
#include "common.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#include "land.gdshaderinc"
uniform vec4 cracks[12]; // x, z, radius, age
uniform sampler2D mirror_tex : hint_default_black, filter_linear, repeat_disable; // the country seen from under the ice, left and right swapped (mirror.gd)
uniform float mirrored = 0.0;
uniform float night = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float flakes(vec2 w) { return (vnoise(w * 3.1) * 0.55 + vnoise(w * 8.3 + 3.0) * 0.30 + vnoise(w * 21.0 + 5.0) * 0.15 - 0.5) * 0.20; }
void fragment() {
	vec2 w = wpos.xz;
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	// a second crack layer below the surface gives the ice depth
	vec2 deep = w - view.xz / max(view.y, 0.15) * 0.35;
	vec3 a = texture(albedo_tex, w * 0.075).rgb, b = texture(albedo_tex, deep * 0.12 + 0.4).rgb;
	vec3 col = a * 0.42 + b * b * 0.30;
	// Snow lies in long tongues drawn out by the wind, and banks up along the shore
	vec2 wind = mat2(vec2(0.86, -0.51), vec2(0.51, 0.86)) * w;
	float drift = fbm(vec2(wind.x * 0.018, wind.y * 0.075)) * 0.62 + fbm(vec2(wind.x * 0.10, wind.y * 0.42)) * 0.28 + fbm(w * 1.1) * 0.12;
	float bed = height(w) - wpos.y;
	float shore = smoothstep(-2.6, -0.1, bed + (fbm(w * 0.09) - 0.5) * 2.4);
	// Near by the crust breaks off in small flakes with a lip that catches the light; far off only the soft tongue is left
	float close = 1.0 - smoothstep(12.0, 60.0, length(VERTEX));
	float flake = flakes(w);
	float lie = drift + shore * 0.45 + flake * close - 0.53;
	float dust = smoothstep(mix(-0.07, -0.014, close), mix(0.07, 0.022, close), lie);
	float powder = smoothstep(-0.13, 0.0, lie) * (1.0 - dust) * close;
	// Long pressure cracks: white seams that wander over the whole lake
	vec2 bent = w + (vec2(fbm(w * 0.045), fbm(w * 0.045 + 19.0)) - 0.5) * 26.0;
	float field = fbm(bent * 0.022 + 7.0);
	float seam = abs(field - 0.5) / max(fwidth(field), 0.0011);
	float crack = (1.0 - smoothstep(0.0, 1.6, seam)) * (1.0 - smoothstep(60.0, 190.0, length(VERTEX)));
	float hole = 0.0, rim = 0.0;
	for (int i = 0; i < 12; i++) {
		if (cracks[i].z <= 0.0) continue;
		float d = distance(w, cracks[i].xy) + (fbm(w * 1.3) - 0.5) * 2.0 - cracks[i].z;
		hole = max(hole, smoothstep(0.1, -0.1, d) * cracks[i].w);
		rim = max(rim, smoothstep(1.3, 0.0, abs(d)));
	}
	col = mix(col, vec3(0.55, 0.66, 0.74), crack * 0.55);
	col = mix(col, vec3(0.60, 0.64, 0.70), max(dust * mix(0.94, 0.84 + 0.16 * smoothstep(0.0, 0.10, lie), close), powder * 0.22));
	col = mix(col, vec3(0.75, 0.86, 0.95), rim * 0.6);
	col = mix(col, vec3(0.006, 0.012, 0.02), hole);
	ALBEDO = col;
	float scuff = fbm(w * 5.0) * 0.6 + a.r * 0.8;
	ROUGHNESS = mix(mix(0.24 + 0.26 * scuff, 0.78, dust), 0.05, hole);
	SPECULAR = mix(0.5, 0.3, dust);
	vec3 n = texture(normal_tex, w * 0.075).xyz * 2.0 - 1.0;
	vec3 sn = texture(snow_n, w * 0.4).xyz * 2.0 - 1.0;
	vec2 wave = vec2(sin(w.x * 3.0 + TIME * 1.4), cos(w.y * 3.4 + TIME)) * 0.04;
	vec2 o = mix(mix(n.xy * 0.34 + sn.xy * 0.10 + (vec2(fbm(w * 1.7), fbm(w * 1.7 + 31.0)) - 0.5) * 0.10, sn.xy * 0.5, dust), wave, hole);
	// The lip of the crust: the slope of its thickness, only where it breaks off
	float lip = smoothstep(-0.02, 0.0, lie) * (1.0 - smoothstep(0.0, 0.06, lie)) * close * (1.0 - hole);
	if (lip > 0.0) o -= clamp(vec2(flakes(w + vec2(0.02, 0.0)) - flake, flakes(w + vec2(0.0, 0.02)) - flake) * 50.0, -0.9, 0.9) * lip;
	NORMAL = normalize((VIEW_MATRIX * vec4(o.x, 1.0, o.y, 0.0)).xyz);
	float bare = 1.0 - dust;
	if (mirrored > 0.0 && bare > 0.01) {
		// The bare ice shows what stands over it: sharp at its foot, drawn out along the line of sight by whatever is rough
		vec2 at = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + vec2(-o.x, o.y) * 0.035;
		float blur = ROUGHNESS * 0.055, turn = hash12(FRAGCOORD.xy) - 0.5;
		vec3 back = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			float k = (float(i) + turn) / 5.0 - 0.5;
			back += min(textureLod(mirror_tex, clamp(at + vec2(k * k * sign(k) * 0.35, k) * blur, 0.001, 0.999), 0.0).rgb, vec3(6.0));
		}
		float graze = pow(1.0 - clamp(dot(normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.7)), VIEW), 0.0, 1.0), 5.0);
		EMISSION = back / 6.0 * (0.05 + 0.95 * graze) * (1.0 - 0.55 * ROUGHNESS) * bare * mirrored;
		SPECULAR *= mix(1.0, 0.12, bare * mirrored);
	}
	if (night > 0.0 && bare > 0.01) {
		// Something burns blue in the depth of the ice when it is dark: veins that swell and sink, and never where one stands
		vec2 low = w - view.xz / max(view.y, 0.15) * 1.1;
		float vein = abs(fbm(low * 0.16 + 3.0) - 0.5) + abs(fbm(low * 0.55) - 0.5) * 0.35;
		float swell = smoothstep(0.42, 0.68, fbm(low * 0.035 + vec2(TIME * 0.018, 8.0)));
		vec3 cold = vec3(0.015, 0.12, 0.62) * exp(-vein * vein * 900.0) + vec3(0.004, 0.030, 0.13) * exp(-vein * 14.0);
		EMISSION += cold * swell * night * bare * (0.6 + 0.8 * b.b) * smoothstep(1.5, 6.0, length(VERTEX));
	}
}
