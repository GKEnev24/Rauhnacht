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
uniform sampler2D rock_r : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_r : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needles_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needles_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needles_r : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cell = 0.5;
uniform float size = 1537.0;
uniform vec3 eye;
uniform float scorch = 0.0;
global uniform float wind_strength;
varying vec3 wpos;

float height(vec2 w) { return textureLod(height_tex, (w + size * 0.5) / size, 0.0).r; }
// How deep the snow lies above the hard ground: thin on trodden ways, drifted in the open, gone where feet have been.
float cover(vec2 w, vec3 m) {
	float open = 1.0 - smoothstep(0.12, 0.5, m.r);
	float drift = vnoise(w * 0.55) * 0.55 + vnoise(w * 1.7 + 4.0) * 0.30 + vnoise(w * 4.6 + 8.0) * 0.15;
	return open * mix(0.10, 0.06, m.g) * (0.35 + drift);
}
float trodden(vec2 w) { return textureLod(trail_tex, w / 64.0, 0.0).r; }

void vertex() {
	// Odd vertices slide onto even ones near the rim, so neighbouring rings meet without cracks
	vec2 p = VERTEX.xz / cell;
	float k = smoothstep(0.80, 0.97, max(abs(p.x), abs(p.y)) / 64.0);
	p -= fract(p * 0.5) * 2.0 * k;
	vec2 w = p * cell + NODE_POSITION_WORLD.xz;
	float h = height(w);
	if (max(abs(w.x), abs(w.y)) > size * 0.5 - 1.0) h -= 400.0; // the map ends here: the far mountains take over
	float near = smoothstep(30.0, 22.0, distance(w, CAMERA_POSITION_WORLD.xz));
	vec3 m = textureLod(mask_tex, (w + size * 0.5) / size, 0.0).rgb;
	h += cover(w, m) * (1.0 - min(trodden(w) * 1.15, 1.0) * near);
	VERTEX = vec3(p.x * cell, h, p.y * cell);
	wpos = vec3(w.x, h, w.y);
}

// The masks have one sample a metre: read between them on a curve, so no squares show
vec3 mask(vec2 w) {
	vec2 q = w + size * 0.5 - 0.5, i = floor(q), f = q - i;
	return textureLod(mask_tex, (i + f * f * (3.0 - 2.0 * f) + 0.5) / size, 0.0).rgb;
}
// Only the sides that a slope really shows are read
vec3 tri(sampler2D t, vec3 p, vec3 b) {
	vec3 c = vec3(0.0);
	if (b.x > 0.0) c += texture(t, p.zy).rgb * b.x;
	if (b.y > 0.0) c += texture(t, p.xz).rgb * b.y;
	if (b.z > 0.0) c += texture(t, p.xy).rgb * b.z;
	return c;
}

void fragment() {
	vec2 w = wpos.xz;
	float dist = length(VERTEX);
	float e = 1.6;
	vec3 gn = normalize(vec3(height(w - vec2(e, 0)) - height(w + vec2(e, 0)), 2.0 * e, height(w - vec2(0, e)) - height(w + vec2(0, e))));
	vec3 m = mask(w);
	float n0 = fbm(w * 0.021 + 3.0), n1 = fbm(w * 0.11), n2 = fbm(w * 0.9 + 7.0);
	float far = smoothstep(25.0, 140.0, dist);

	// The lie of the drifts, from the same field that lifts the ground
	vec3 dn = vec3(0.0);
	if (dist < 60.0) {
		float d = 0.16, near = smoothstep(30.0, 22.0, dist);
		float a0 = cover(w - vec2(d, 0), m), a1 = cover(w + vec2(d, 0), m), b0 = cover(w - vec2(0, d), m), b1 = cover(w + vec2(0, d), m);
		dn = vec3(a0 - a1, 0.0, b0 - b1) / (2.0 * d) * smoothstep(60.0, 30.0, dist) * 1.4;
	}

	// Snow: grain near by, crust and wind marks at a few metres, broad tone across a field
	vec3 s1 = texture(snow_n, w * 0.43).xyz * 2.0 - 1.0;
	vec3 s2 = texture(snow_n, w.yx * 0.093 + 0.2).xyz * 2.0 - 1.0;
	float grain = texture(snow_c, w * 0.43).r * 0.5 + texture(snow_c, w.yx * 0.093 + 0.2).r * 0.5;
	float rip = sin(dot(w, vec2(0.8, 0.6)) * 6.5 + n1 * 14.0 + vnoise(w * 0.7) * 3.0) * smoothstep(0.48, 0.72, n1) * (1.0 - far);
	vec3 sa = mix(vec3(0.48, 0.52, 0.59), vec3(0.74, 0.76, 0.79), clamp(grain * 1.5 - 0.28 + (n1 - 0.5) * 0.45 + (n0 - 0.5) * 0.4, 0.0, 1.0));
	vec3 n = normalize(gn + dn + vec3(s1.x * 0.55 * (1.0 - far) + s2.x * 0.45 + rip * 0.06, 0.0, s1.y * 0.55 * (1.0 - far) + s2.y * 0.45 + rip * 0.045));
	vec3 alb = sa;
	float rough_ = mix(0.62, 0.78, grain), ao = 1.0, bare = 0.0;

	// Under the trees and in wind-scoured places the ground shows between the snow
	float thin = m.g * 0.62 + smoothstep(0.56, 0.74, n0 * 0.5 + n1 * 0.5) * 0.45;
	float litter = thin * 0.72 + n2 * 0.42 - dn.x * 0.25;
	if (litter > 0.37) { // less than that cannot come through, whatever the needles look like
		vec3 fc = mix(texture(needles_c, w * 0.31).rgb, texture(needles_c, w.yx * 0.083).rgb, 0.35);
		vec3 fr = texture(needles_r, w * 0.31).rgb;
		litter = smoothstep(0.52, 0.74, litter + (fr.b - 0.5) * 0.30);
		vec3 fn = texture(needles_n, w * 0.31).xyz * 2.0 - 1.0;
		alb = mix(alb, fc * vec3(0.62, 0.50, 0.40) * (0.7 + 0.5 * n1), litter * 0.92);
		rough_ = mix(rough_, 0.9, litter);
		n = normalize(mix(n, normalize(gn + vec3(fn.x, 0.0, fn.y) * 1.1), litter));
		ao = mix(ao, fr.r, litter);
		bare = litter;
	}

	// Trodden ways: dark mud, stones, frozen puddles, slush pushed to the edges
	if (m.r > 0.02) {
		vec3 mr = texture(mud_r, w * 0.38).rgb;
		float road = smoothstep(0.34, 0.66, m.r * 0.74 + (mr.b - 0.5) * 0.5 + (n1 - 0.5) * 0.45 + (n2 - 0.5) * 0.25 - 0.05);
		vec3 mc = mix(texture(mud_c, w * 0.38).rgb, texture(mud_c, w.yx * 0.11).rgb, 0.35);
		vec3 mn = texture(mud_n, w * 0.38).xyz * 2.0 - 1.0;
		float slush = smoothstep(0.10, 0.45, m.r) * (1.0 - road);
		alb = mix(alb, sa * vec3(0.66, 0.63, 0.60), slush * 0.7);
		rough_ = mix(rough_, 0.42, slush * 0.7);
		float wet = smoothstep(0.50, 0.70, n1 * 0.55 + vnoise(w * 0.6 + 2.0) * 0.5 - (mr.b - 0.5) * 0.4) * road;
		alb = mix(alb, mc * vec3(1.22, 1.06, 0.94) * mix(1.0, 0.50, wet), road);
		rough_ = mix(rough_, mix(mix(0.62, 0.95, mr.g), 0.26, wet), road);
		n = normalize(mix(n, normalize(gn + vec3(mn.x, 0.0, mn.y) * mix(0.95, 0.3, wet) * (1.0 - far * 0.6)), road));
		ao = mix(ao, mr.r, road);
		bare = max(bare, road);
	}

	// Steep ground sheds its snow: one great face of rock with snow lying on its ledges
	float steep = 1.0 - gn.y;
	float rk = smoothstep(0.17, 0.30, steep + (n1 - 0.5) * 0.16 + (n0 - 0.5) * 0.12 + (n2 - 0.5) * 0.05);
	if (rk > 0.01) {
		vec3 b = pow(abs(gn), vec3(5.0));
		b = max(b / (b.x + b.y + b.z) - 0.08, 0.0);
		b /= b.x + b.y + b.z;
		vec3 q = wpos + vec3(n1, n0, n2) * 1.5;
		vec3 rc = mix(tri(rock_c, q * 0.034, b), tri(rock_c, q * 0.16 + 0.37, b), mix(0.55, 0.15, far));
		vec3 rr = tri(rock_r, q * 0.16 + 0.37, b), rb = tri(rock_r, q * 0.034, b);
		vec3 big = tri(rock_n, q * 0.034, b) * 2.0 - 1.0, small = tri(rock_n, q * 0.16 + 0.37, b) * 2.0 - 1.0;
		vec3 side = normalize(cross(gn, vec3(0.0, 0.0, 1.0) + gn.yzx * 0.01)), up = cross(side, gn);
		vec3 rn = normalize(gn + (side * big.x - up * big.y) * 1.15 + (side * small.x - up * small.y) * 0.75 * (1.0 - far * 0.7));
		float g = dot(rc, vec3(0.3, 0.6, 0.1));
		vec3 rock = mix(vec3(g), rc, 0.30) * vec3(0.72, 0.76, 0.84) * (0.55 + 0.75 * n0) * (0.8 + 0.4 * n2);
		float ledge = smoothstep(0.56, 0.74, rn.y * 0.80 + (n1 - 0.5) * 0.55 + (n2 - 0.5) * 0.30 + (0.5 - rb.b) * 0.25 - steep * 0.25 + 0.08);
		alb = mix(alb, mix(rock, sa * 0.96, ledge), rk);
		rough_ = mix(rough_, mix(mix(0.55, 0.95, rr.g), 0.72, ledge), rk);
		n = normalize(mix(n, normalize(mix(rn, gn + (rn - gn) * 0.35, ledge)), rk));
		ao = mix(ao, mix(rr.r * rb.r, 1.0, ledge), rk);
		bare = max(bare, rk * (1.0 - ledge));
	}

	// Footprints and drag marks around the player
	if (dist < 30.0) {
		float d = 0.09;
		float t = trodden(w);
		float tx = trodden(w + vec2(d, 0)) - trodden(w - vec2(d, 0)), ty = trodden(w + vec2(0, d)) - trodden(w - vec2(0, d));
		float soft = (1.0 - bare * 0.8) * smoothstep(30.0, 22.0, dist);
		n = normalize(n + vec3(tx, 0.0, ty) * 1.1 * soft);
		alb *= 1.0 - t * 0.30 * soft;
		ao *= 1.0 - t * 0.35 * soft;
	}
	alb = mix(alb, vec3(0.02), scorch * smoothstep(0.35, 0.6, n1 * 0.6 + n2 * 0.5));
	// Loose snow smokes over the ground in long snakes, thickest in the gusts
	if (dist < 90.0 && wind_strength > 0.26) {
		vec2 q = vec2(dot(w, vec2(0.926, 0.377)), dot(w, vec2(-0.377, 0.926)));
		float blow = TIME * (2.2 + 4.5 * wind_strength);
		q.y += (vnoise(vec2(q.x * 0.16 - blow * 0.10, q.y * 0.21)) - 0.5) * 3.0;
		float snake = vnoise(vec2(q.x * 0.34 - blow, q.y * 0.95)) * 0.50 + vnoise(vec2(q.x * 0.9 - blow * 2.1, q.y * 2.6)) * 0.28 + vnoise(vec2(q.x * 3.1 - blow * 5.0, q.y * 7.0)) * 0.22;
		float gust = smoothstep(0.38, 0.72, vnoise(vec2(q.x * 0.035 - blow * 0.06, q.y * 0.05)));
		float veil = smoothstep(0.42, 0.88, snake) * gust * smoothstep(0.25, 1.0, wind_strength) * smoothstep(90.0, 40.0, dist) * smoothstep(1.5, 5.0, dist);
		alb = mix(alb, vec3(0.80, 0.83, 0.88), veil * 0.55);
		n = normalize(mix(n, gn, veil * 0.7));
		rough_ = mix(rough_, 0.95, veil);
	}
	// Shadows of clouds travel over the open valley
	float shade = smoothstep(0.40, 0.64, vnoise(w * 0.0085 - TIME * vec2(0.020, 0.008)) * 0.65 + vnoise(w * 0.021 - TIME * vec2(0.034, 0.013)) * 0.35);
	alb *= mix(0.74, 1.04, shade);
	ALBEDO = alb;
	ROUGHNESS = rough_;
	SPECULAR = 0.4;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	if (dist < 16.0 && bare < 1.0) EMISSION = vec3(0.8, 0.9, 1.0) * glints(wpos, view, dist) * 0.6 * (1.0 - bare);
}
