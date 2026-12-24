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
// Metres from the middle of the nearest road: with a sign for left and right of it, and without
uniform sampler2D road_tex : filter_linear, repeat_disable;
uniform sampler2D patchy_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patchy_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patchy_r : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_r : filter_linear_mipmap_anisotropic, repeat_enable;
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
// Where in the road: metres from its middle. The carts do not drive with a ruler.
float lane(vec2 w) {
	vec2 d = textureLod(road_tex, (w + size * 0.5) / size, 0.0).rg;
	// Halfway between two roads left turns into right, and reading between the two would find a road there
	return (d.g - abs(d.r) > 0.6 ? d.g : d.r) + (vnoise(w * 0.13) - 0.5) * 0.55;
}
// Two ruts, and here and there the older pair of somebody who kept further to one side
float ruts(float s, vec2 w) {
	// Ragged at the edges, deeper here than there, and now and then trodden or blown shut
	s += (vnoise(w * 2.3) - 0.5) * 0.16 + (vnoise(w * 7.0 + 3.0) - 0.5) * 0.09;
	float open = mix(0.30, 1.0, smoothstep(0.26, 0.50, vnoise(w * 0.34 + 1.0) * 0.6 + vnoise(w * 1.5) * 0.4));
	float a = (1.0 - smoothstep(0.05, 0.27, abs(abs(s) - 0.74))) * open;
	float b = (1.0 - smoothstep(0.06, 0.20, abs(abs(s - 0.42) - 0.74))) * smoothstep(0.50, 0.64, vnoise(w * 0.045 + 9.0)) * 0.62 * open;
	return max(a, b);
}
// The road pressed into the snow, and the snow it has pushed aside
float relief(vec2 w) {
	float s = lane(w);
	if (abs(s) > 4.5) return 0.0;
	float bank = exp(-pow((abs(s) - 2.35) / 0.42, 2.0)) * (0.35 + 0.95 * vnoise(w * 1.3 + 2.0));
	return bank * 0.11 + 0.02 - ruts(s, w) * 0.045 + (vnoise(w * 3.1) - 0.5) * 0.02;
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
	h += (cover(w, m) + (near > 0.0 ? relief(w) * near : 0.0)) * (1.0 - min(trodden(w) * 1.15, 1.0) * near);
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
	float s = lane(w);
	float town = 1.0 - smoothstep(30.0, 40.0, length(w - vec2(0.0, 300.0)) + (n1 - 0.5) * 14.0);
	float cart = (1.0 - smoothstep(1.75, 2.5, abs(s) + (n1 - 0.5) * 0.7 + (n2 - 0.5) * 0.5)) * (1.0 - town);
	m.r *= mix(smoothstep(2.4, 4.6, abs(s)), 1.0, town);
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
		if (town > 0.0) {
			// The square and its lanes are paved; snow is trodden into the joints and lies where nobody walks
			vec3 cc = texture(cobble_c, w * 0.46).rgb, cr = texture(cobble_r, w * 0.46).rgb;
			vec3 cn = texture(cobble_n, w * 0.46).xyz * 2.0 - 1.0;
			float lies = smoothstep(0.42, 0.62, n1 * 0.55 + n2 * 0.30 + (0.5 - cr.b) * 0.55 + (1.0 - m.r) * 0.45 - 0.02);
			float p = town * smoothstep(0.10, 0.35, m.r);
			float ice = smoothstep(0.55, 0.75, vnoise(w * 0.45 + 5.0)) * (1.0 - lies);
			vec3 stones = mix(vec3(dot(cc, vec3(0.33))), cc, 0.45) * mix(0.46, 0.30, ice) * vec3(0.98, 1.0, 1.06);
			alb = mix(alb, mix(stones, sa * 0.80, lies), p);
			rough_ = mix(rough_, mix(mix(0.72, 0.22, ice), 0.7, lies), p);
			n = normalize(mix(n, normalize(gn + vec3(cn.x, 0.0, cn.y) * mix(1.15, 0.35, max(lies, ice * 0.6)) * (1.0 - far * 0.6)), p));
			ao = mix(ao, mix(cr.r, 1.0, lies), p);
			bare = mix(bare, 1.0 - lies, p);
		}
	}
	// The cart road: snow packed hard and grey, trodden through between the wheels, two ruts worn down to frozen grit
	if (cart > 0.01 || abs(s) < 3.4) {
		vec3 pc = mix(texture(patchy_c, w * 0.29).rgb, texture(patchy_c, w.yx * 0.071 + 0.3).rgb, mix(0.25, 0.55, far));
		vec3 pr = texture(patchy_r, w * 0.29).rgb;
		vec3 pn = texture(patchy_n, w * 0.29).xyz * 2.0 - 1.0;
		vec3 gc = mix(texture(mud_c, w * 0.52).rgb, texture(mud_c, w.yx * 0.17).rgb, 0.3);
		vec3 gr = texture(mud_r, w * 0.52).rgb;
		vec3 mn = texture(mud_n, w * 0.52).xyz * 2.0 - 1.0;
		gc = mix(vec3(dot(gc, vec3(0.33))), gc, 0.38) * vec3(0.98, 0.95, 0.92);
		float wheel = ruts(s, w) * cart;
		// Hooves and boots between the ruts break the crust; fresh snow has blown over other stretches
		float hoof = (1.0 - smoothstep(0.25, 0.62, abs(s))) * smoothstep(0.40, 0.62, n1 * 0.6 + n2 * 0.4) * 0.6;
		float blown = smoothstep(0.52, 0.68, n0 * 0.55 + n1 * 0.45 + 0.02);
		float grit = clamp(wheel * mix(1.15, 0.45, blown) + hoof * (1.0 - blown) + (gr.b - 0.5) * 0.5 * wheel, 0.0, 1.0);
		grit = smoothstep(0.24, 0.72, grit + (n2 - 0.5) * 0.35 * step(0.02, grit) - pr.b * 0.10);
		float dirty = 0.35 + 0.65 * smoothstep(0.35, 0.65, n1 * 0.5 + n2 * 0.5);
		vec3 packed_ = mix(sa * vec3(0.80, 0.81, 0.83), pc * vec3(0.66, 0.65, 0.66), dirty * (1.0 - blown * 0.8));
		float ice = smoothstep(0.52, 0.70, vnoise(w * vec2(0.8, 0.8) + 3.0) * 0.6 + n1 * 0.4) * wheel;
		vec3 low = mix(gc * 1.55, vec3(0.085, 0.10, 0.12), ice * 0.7);
		// What the wheels squeeze out lies soiled beside them
		float s3 = s + (vnoise(w * 1.7 + 6.0) - 0.5) * 0.3;
		packed_ *= mix(vec3(1.0), vec3(0.62, 0.57, 0.52), (1.0 - smoothstep(0.18, 0.58, abs(abs(s3) - 0.74))) * (1.0 - blown * 0.7) * 0.8);
		alb = mix(alb, mix(packed_, low, grit * 0.92), cart);
		rough_ = mix(rough_, mix(mix(0.58, 0.72, pr.g), mix(mix(0.55, 0.92, gr.g), 0.16, ice), grit), cart);
		float e2 = 0.10;
		vec3 rn = vec3(relief(w - vec2(e2, 0.0)) - relief(w + vec2(e2, 0.0)), 0.0, relief(w - vec2(0.0, e2)) - relief(w + vec2(0.0, e2))) / (2.0 * e2) * smoothstep(70.0, 35.0, dist);
		vec3 grain_n = mix(vec3(pn.x, 0.0, pn.y) * mix(0.75, 0.35, blown), vec3(mn.x, 0.0, mn.y) * mix(0.95, 0.12, ice), grit) * (1.0 - far * 0.6);
		n = normalize(mix(n, normalize(gn + grain_n), cart) + rn * 1.25);
		ao = mix(ao, mix(mix(1.0, pr.r, 0.6), gr.r, grit) * (1.0 - wheel * 0.22), cart);
		bare = max(bare * (1.0 - cart), cart * (0.35 + 0.65 * grit));
		// Snow thrown up along the edge is lumpy and a little soiled
		float bank = exp(-pow((abs(s) - 2.45) / 0.55, 2.0)) * (1.0 - cart) * (1.0 - town);
		alb = mix(alb, sa * vec3(0.86, 0.85, 0.85), bank * 0.6 * (0.4 + n2));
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
