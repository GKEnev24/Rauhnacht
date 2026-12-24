shader_type sky;
// The winter sky: by night stars, moon, drifting cloud and aurora; by day the low sun behind bright cloud.
uniform vec3 zenith : source_color = vec3(0.012, 0.025, 0.07);
uniform vec3 horizon : source_color = vec3(0.09, 0.14, 0.25);
uniform float stars = 0.5;
uniform float aurora = 0.0;
uniform float cloud = 0.6;
uniform vec3 moon_dir = vec3(-0.45, 0.42, -0.6);
// 0 by night, 1 by day; and the colour of the light
uniform float day = 0.0;
uniform vec3 light_c : source_color = vec3(1.0, 0.94, 0.86);

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise2(p) * 0.5 + noise2(p * 2.1 + 5.0) * 0.27 + noise2(p * 4.3 + 9.0) * 0.15 + noise2(p * 8.7) * 0.08; }

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 col = mix(horizon, zenith, pow(smoothstep(0.0, 0.65, h), 0.65));
	if (AT_CUBEMAP_PASS) {
		COLOR = col + vec3(0.03, 0.16, 0.11) * aurora * h;
	} else {
		vec3 m = normalize(moon_dir);
		float md = dot(d, m);
		vec2 p = d.xz / (h + 0.18);
		float c = smoothstep(0.42, 0.85, fbm(p * 1.1 + TIME * 0.006) + cloud * 0.35 - 0.12) * smoothstep(0.02, 0.2, h);
		// Torn scud below the high cloud: it moves faster, and its rims catch the moon
		vec2 low_ = d.xz / (h + 0.10);
		float body = fbm(low_ * 2.1 + vec2(TIME * 0.022, TIME * 0.008));
		float scud = smoothstep(0.50, 0.72, body + cloud * 0.16) * smoothstep(0.03, 0.22, h) * 0.75;
		float rim = scud * (1.0 - scud) * 4.0;
		c = max(c, scud);
		// Stars on a cube-ish grid
		vec2 sp = vec2(atan(d.z, d.x) * 42.0 * sqrt(max(1.0 - d.y * d.y, 0.05)), asin(clamp(d.y, -1.0, 1.0)) * 42.0) * 1.8;
		vec2 id = floor(sp);
		float r = hash(id);
		vec2 o = fract(sp) - 0.5 - (vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5) * 0.7;
		float s = smoothstep(0.86, 1.0, r) * smoothstep(0.11 * r, 0.0, length(o)) * (0.65 + 0.35 * sin(TIME * (1.0 + r * 4.0) + r * 90.0));
		col += mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.86, 0.7), hash(id + 1.0)) * s * stars * 1.7 * smoothstep(0.04, 0.3, h) * (1.0 - c);
		// Moon with halo
		float disc = smoothstep(0.99988, 0.99993, md) * (1.0 - day);
		float mare = 0.78 + 0.22 * fbm(d.xy * 60.0);
		col += vec3(0.95, 0.96, 1.0) * disc * mare * 1.7 * (1.0 - c * 0.7);
		col += (1.0 - day) * vec3(0.35, 0.48, 0.75) * (pow(max(md, 0.0), 220.0) * 0.45 + pow(max(md, 0.0), 14.0) * 0.10);
		vec3 night_cloud = horizon * 0.85 + vec3(0.10, 0.13, 0.19) * pow(max(md, 0.0), 6.0);
		vec3 day_cloud = mix(horizon, vec3(0.82, 0.86, 0.92), 0.55) * (0.72 + 0.28 * body) + light_c * pow(max(md, 0.0), 5.0) * 0.35;
		// The sun: a blinding core, and a glow that the cloud swallows only in part
		col += day * light_c * (smoothstep(0.99975, 0.99992, md) * 9.0 * (1.0 - c) + pow(max(md, 0.0), 420.0) * 1.4 + pow(max(md, 0.0), 24.0) * 0.28 * (1.0 - 0.6 * c));
		col = mix(col, mix(night_cloud, day_cloud, day), c * mix(0.72, 0.85, day));
		col += mix(vec3(0.30, 0.38, 0.55), light_c, day) * rim * pow(max(md, 0.0), 10.0) * 0.55;
		// Now and then a star falls
		float n_ = floor(TIME / 23.0), k_ = fract(TIME / 23.0) * 23.0;
		vec3 s0 = normalize(vec3(hash(vec2(n_, 1.0)) - 0.5, 0.35 + 0.3 * hash(vec2(n_, 2.0)), hash(vec2(n_, 3.0)) - 0.5));
		vec3 go = normalize(cross(s0, vec3(hash(vec2(n_, 4.0)) - 0.5, 1.0, 0.2)) - vec3(0.0, 0.35, 0.0));
		float head_ = k_ * 0.75, on_ = dot(d - s0, go), side_ = length((d - s0) - go * on_);
		col += vec3(0.8, 0.9, 1.0) * smoothstep(0.0016, 0.0, side_) * smoothstep(head_ - 0.16, head_, on_) * step(on_, head_) * smoothstep(0.75, 0.3, k_) * stars * (1.0 - c) * 1.6;
		// Aurora: folded curtains, brighter at the hem
		if (aurora > 0.01 && d.y > 0.03) {
			vec3 acc = vec3(0.0);
			for (int i = 0; i < 14; i++) {
				float hh = 0.75 + float(i) * 0.075;
				vec2 q = d.xz / (d.y + 0.12) * hh;
				float fold = noise2(q * 0.55 + TIME * 0.02) * 3.2 + q.x * 0.35;
				float band = exp(-pow(abs(sin(q.y * 0.75 + fold)) * 3.4, 2.0));
				float ray = 0.45 + 0.55 * noise2(vec2(q.x * 7.0 + fold * 3.0, TIME * 0.25));
				float f = float(i) / 13.0;
				acc += mix(vec3(0.10, 0.95, 0.52), vec3(0.42, 0.24, 0.95), f * f + 0.05) * band * ray * exp(-f * 2.4);
			}
			col += acc * 0.17 * aurora * smoothstep(0.03, 0.30, d.y) * (1.0 - c * 0.6);
		}
		COLOR = col;
	}
}
