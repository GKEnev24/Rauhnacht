shader_type spatial;
// The valley: a camera-following grid lifted by the height map, dressed in snow, rock, mud and forest floor.
#include "common.gdshaderinc"
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D trail_tex : filter_linear, repeat_enable;
uniform sampler2D snow_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_r : filter_linear_mipmap, repeat_enable;
uniform float cell = 0.5;
uniform float size = 1537.0;
uniform vec3 eye;
uniform float scorch = 0.0;
varying vec3 wpos;

float height(vec2 w) { return textureLod(height_tex, (w + size * 0.5) / size, 0.0).r; }

void vertex() {
	// Odd vertices slide onto even ones near the rim, so neighbouring rings meet without cracks
	vec2 p = VERTEX.xz / cell;
	float k = smoothstep(0.80, 0.97, max(abs(p.x), abs(p.y)) / 64.0);
	p -= fract(p * 0.5) * 2.0 * k;
	vec2 w = p * cell + NODE_POSITION_WORLD.xz;
	VERTEX = vec3(p.x * cell, height(w), p.y * cell);
	wpos = vec3(w.x, VERTEX.y, w.y);
}

void fragment() {
	vec2 w = wpos.xz;
	float dist = length(VERTEX);
	float e = 1.0;
	vec3 gn = normalize(vec3(height(w - vec2(e, 0)) - height(w + vec2(e, 0)), 2.0 * e, height(w - vec2(0, e)) - height(w + vec2(0, e))));
	vec3 m = texture(mask_tex, (w + size * 0.5) / size).rgb;
	float n1 = fbm(w * 0.11), n2 = fbm(w * 0.9 + 7.0);

	// Snow at two scales, with wind ripples
	vec3 sc = texture(snow_c, w * 0.31).rgb * 0.55 + texture(snow_c, w * 0.047 + 0.3).rgb * 0.45;
	vec3 sa = mix(vec3(0.66, 0.71, 0.80), vec3(0.86, 0.89, 0.94), clamp(sc.r * 1.25 - 0.15 + (n1 - 0.5) * 0.4, 0.0, 1.0));
	vec3 sn = texture(snow_n, w * 0.31).xyz * 2.0 - 1.0;
	vec3 sn2 = texture(snow_n, w.yx * 0.061).xyz * 2.0 - 1.0;
	float rip = sin((w.x * 0.8 + w.y * 0.6 + n1 * 5.0) * 5.5) * smoothstep(0.45, 0.7, n1);
	vec3 n = normalize(gn + vec3(sn.x * 0.42 + sn2.x * 0.5 + rip * 0.035, 0.0, sn.y * 0.42 + sn2.y * 0.5 + rip * 0.026));
	vec3 alb = sa;
	float rough_ = 0.70, ao = 1.0;

	// Under the trees: needles, twigs, thin snow
	float litter = m.g * smoothstep(0.42, 0.72, n2 + (texture(dirt_r, w * 0.4).b - 0.5) * 0.7) * 0.75;
	vec3 dc = texture(dirt_c, w * 0.36).rgb;
	vec3 dn = texture(dirt_n, w * 0.36).xyz * 2.0 - 1.0;
	vec3 dr = texture(dirt_r, w * 0.36).rgb;
	alb = mix(alb, dc * vec3(0.42, 0.34, 0.27), litter);
	rough_ = mix(rough_, 0.92, litter);

	// Trodden ways: churned mud and slush, pressed snow along the edges
	float ruts = 0.5 + 0.5 * vnoise(w * 1.7);
	float road = smoothstep(0.46, 0.80, m.r * (0.46 + 0.62 * ruts) + (dr.b - 0.5) * 0.35 + (n1 - 0.5) * 0.35);
	alb = mix(alb, sa * vec3(0.72, 0.70, 0.68), smoothstep(0.15, 0.6, m.r) * 0.6);
	alb = mix(alb, dc * vec3(0.36, 0.28, 0.22), road * 0.86);
	rough_ = mix(rough_, mix(0.88, 0.32, smoothstep(0.55, 0.8, n2)), road);
	n = normalize(mix(n, gn + vec3(dn.x, 0.0, dn.y) * 0.9, max(road, litter) * 0.9));

	// Steep ground sheds its snow
	float steep = 1.0 - gn.y;
	float rk = smoothstep(0.24, 0.36, steep + (n2 - 0.5) * 0.16 + (n1 - 0.5) * 0.10);
	if (rk > 0.01) {
		vec3 b = pow(abs(gn), vec3(4.0));
		b /= b.x + b.y + b.z;
		vec2 ux = wpos.zy * 0.12, uz = wpos.xy * 0.12, uy = w * 0.12;
		vec3 rc = texture(rock_c, ux).rgb * b.x + texture(rock_c, uy).rgb * b.y + texture(rock_c, uz).rgb * b.z;
		vec3 rx = texture(rock_n, ux).xyz * 2.0 - 1.0, ry = texture(rock_n, uy).xyz * 2.0 - 1.0, rz = texture(rock_n, uz).xyz * 2.0 - 1.0;
		vec3 rn = normalize(gn + vec3(0.0, rx.y, rx.x) * b.x * 1.3 + vec3(ry.x, 0.0, ry.y) * b.y * 1.3 + vec3(rz.x, rz.y, 0.0) * b.z * 1.3);
		float ledge = smoothstep(0.50, 0.78, rn.y + (n2 - 0.5) * 0.3);
		vec3 rock = rc * vec3(0.80, 0.84, 0.92) * (0.7 + 0.6 * n1);
		alb = mix(alb, mix(rock, sa, ledge), rk);
		rough_ = mix(rough_, mix(0.82, 0.70, ledge), rk);
		n = normalize(mix(n, rn, rk));
	}

	// Footprints and drag marks around the player
	if (dist < 34.0) {
		vec2 tu = w / 64.0;
		float px = 1.0 / 768.0;
		float t = texture(trail_tex, tu).r;
		float tx = texture(trail_tex, tu + vec2(px, 0)).r - texture(trail_tex, tu - vec2(px, 0)).r;
		float ty = texture(trail_tex, tu + vec2(0, px)).r - texture(trail_tex, tu - vec2(0, px)).r;
		float soft = (1.0 - rk) * (1.0 - road * 0.6) * smoothstep(34.0, 24.0, dist);
		n = normalize(n + vec3(tx, 0.0, ty) * 2.3 * soft);
		alb *= 1.0 - t * 0.36 * soft;
		ao *= 1.0 - t * 0.4 * soft;
	}
	alb = mix(alb, vec3(0.02), scorch * smoothstep(0.35, 0.6, n1 * 0.6 + n2 * 0.5));
	ALBEDO = alb;
	ROUGHNESS = rough_;
	SPECULAR = 0.35;
	AO = ao;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	EMISSION = vec3(0.8, 0.9, 1.0) * glints(wpos, view, dist) * 0.5 * (1.0 - rk) * (1.0 - road);
}
