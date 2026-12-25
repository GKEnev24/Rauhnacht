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
uniform float ore = 0.0; // 1 where silver runs through the rock
uniform float bare = 0.0; // 1 for loose stones: no earth lies on them
uniform vec4 glow : source_color = vec4(0.0);
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Hollows packed side by side, each a shallow bowl round its own middle: slope in xy, nearness of a rim in z
vec3 bowls(vec2 p) {
	p = p * vec2(0.75, 1.15) + vec2(vnoise(p * 0.8), vnoise(p * 0.8 + 31.0)) * 1.3;
	vec2 cell = floor(p), best = vec2(0.0);
	float d1 = 9.0, d2 = 9.0;
	for (int k = 0; k < 9; k++) {
		vec2 c = cell + vec2(float(k % 3), float(k / 3)) - 1.0;
		vec2 to = p - c - 0.5 - (vec2(hash12(c), hash12(c + 57.0)) - 0.5) * 0.8;
		float d = dot(to, to);
		if (d < d1) { d2 = d1; d1 = d; best = to; }
		else d2 = min(d2, d);
	}
	float edge = d2 - d1;
	return vec3(best * smoothstep(0.0, 0.12, edge), 1.0 - smoothstep(0.0, 0.16, edge));
}

void fragment() {
	vec3 w = pow(abs(normalize(wn)), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 ux = wpos.zy * scale, uy = wpos.xz * scale, uz = wpos.xy * scale;
	vec3 a = texture(albedo_tex, ux).rgb * w.x + texture(albedo_tex, uy).rgb * w.y + texture(albedo_tex, uz).rgb * w.z;
	vec3 o = texture(orm_tex, ux).rgb * w.x + texture(orm_tex, uy).rgb * w.y + texture(orm_tex, uz).rgb * w.z;
	vec3 nx = texture(normal_tex, ux).xyz * 2.0 - 1.0, ny = texture(normal_tex, uy).xyz * 2.0 - 1.0, nz = texture(normal_tex, uz).xyz * 2.0 - 1.0;
	vec3 n = normalize(vec3(nx.xy * 0.9 + wn.zy, wn.x).zyx * w.x + vec3(ny.xy * 0.9 + wn.xz, wn.y).xzy * w.y + vec3(nz.xy * 0.9 + wn.xy, wn.z) * w.z);
	// The same picture again, far larger, so that the eye finds no pattern in a long wall
	vec3 far = texture(albedo_tex, ux.yx * 0.31 + 0.37).rgb * w.x + texture(albedo_tex, uz.yx * 0.31 + 0.37).rgb * w.z + a * w.y;
	a *= mix(vec3(1.0), clamp(dot(far, vec3(0.333)) / 0.30, 0.45, 1.7) * vec3(1.0), 0.75 * (1.0 - deep));
	a *= tint.rgb * (0.7 + 0.6 * fbm(wpos.xz * 0.21 + wpos.y * 0.3));
	if (deep > 0.0) {
		float g = dot(a, vec3(0.333));
		// Meltwater and wind have scooped it into shallow bowls with sharp rims between them
		vec3 bx = w.x > 0.05 ? bowls(wpos.zy) : vec3(0.0), by = w.y > 0.05 ? bowls(wpos.xz) : vec3(0.0), bz = w.z > 0.05 ? bowls(wpos.xy) : vec3(0.0);
		vec3 dent = vec3(0.0, bx.y, bx.x) * w.x + vec3(by.x, 0.0, by.y) * w.y + vec3(bz.x, bz.y, 0.0) * w.z;
		float rim = bx.z * w.x + by.z * w.y + bz.z * w.z;
		// Snow of a thousand winters: thin layers, almost level, a few of them grey with dust
		float level = wpos.y + (fbm(wpos.xz * 0.09) - 0.5) * 2.6;
		float layer = vnoise(vec2(level * 5.0, 3.0)) * 0.6 + vnoise(vec2(level * 14.0, wpos.x * 0.2 + wpos.z * 0.2)) * 0.4;
		float dusty = smoothstep(0.70, 0.86, vnoise(vec2(level * 2.3, 40.0))) * smoothstep(0.35, 0.65, vnoise(vec2((wpos.x + wpos.z) * 0.6, level * 3.0)));
		float cloudy = smoothstep(0.30, 0.75, fbm(vec2(wpos.x + wpos.z, wpos.y * 1.6) * 0.16) * 0.75 + layer * 0.25);
		a = mix(vec3(0.020, 0.095, 0.155), vec3(0.17, 0.29, 0.37), cloudy) * (0.80 + 0.35 * layer) * (0.6 + 0.8 * smoothstep(0.08, 0.6, g));
		float worn = 0.35 + 0.65 * smoothstep(0.35, 0.62, fbm(vec2(wpos.x - wpos.z, wpos.y) * 0.13 + 11.0));
		a *= 1.0 + (rim * 0.30 - 0.10) * worn;
		a = mix(a, vec3(0.075, 0.085, 0.09), dusty * 0.5);
		n = normalize(mix(normalize(wn), n, 0.35) + dent * 0.95 * worn * (1.0 - smoothstep(0.6, 0.9, wn.y)));
		BACKLIGHT = vec3(0.04, 0.14, 0.20);
	}
	float fl = smoothstep(0.72, 0.9, wn.y) * (1.0 - bare);
	a = mix(a, texture(floor_tex, wpos.xz * 0.33).rgb * floor_tint.rgb, fl * 0.85);
	ALBEDO = a;
	ROUGHNESS = clamp(o.g * rough, 0.05, 1.0);
	ROUGHNESS = max(ROUGHNESS, 0.42 * deep);
	SPECULAR = mix(0.5, 0.3, deep);
	AO = o.r;
	if (ore > 0.0) {
		// Steep seams of white quartz a hand wide, threaded with silver, that run on for a few metres and pinch out
		float bend = (fbm(wpos.xz * 0.30 + wpos.y * 0.23) - 0.5) * 1.5 + (vnoise(wpos.xy * 2.6 + wpos.z * 2.6) - 0.5) * 0.12;
		float at = (fract((wpos.x * 0.55 + wpos.z * 0.62 + wpos.y * 0.56 + bend) / 5.5) - 0.5) * 5.5;
		float some = smoothstep(0.52, 0.66, fbm(vec2(wpos.x - wpos.z, wpos.y * 1.7) * 0.17 + 20.0)) * (1.0 - fl) * ore;
		float wide = (0.02 + 0.09 * vnoise(wpos.xy * 0.9 + wpos.z)) * some;
		float quartz = smoothstep(wide, wide * 0.55, abs(at) + (o.g - 0.5) * 0.08) * step(0.01, wide);
		float silver = quartz * smoothstep(0.55, 0.68, vnoise(vec2(at * 40.0, wpos.y * 3.0 + wpos.x * 2.0)));
		ALBEDO = mix(mix(a, vec3(0.34, 0.34, 0.33) * (0.5 + 0.7 * o.g), quartz * 0.7), vec3(0.80, 0.82, 0.85), silver);
		METALLIC = silver;
		ROUGHNESS = mix(ROUGHNESS, 0.32, silver);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float vein = smoothstep(0.035, 0.0, abs(fbm(wpos.xz * 0.35 + wpos.y * 0.5) - 0.5)) * (1.0 - fl);
	EMISSION = glow.rgb * (vein * mix(0.9, 0.0, deep) + 0.035);
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, wpos, vec2(wpos.x + wpos.z * 0.7, wpos.y + wpos.z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
