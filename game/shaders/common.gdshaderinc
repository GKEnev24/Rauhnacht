#ifndef COMMON_IN
#define COMMON_IN
float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// Noise between the corners of a grid. The corners are read from a small picture: one look-up in place of sixteen multiplications
global uniform sampler2D lattice : filter_linear, repeat_enable;
float vnoise(vec2 p) {
	vec2 q = floor(p), f = p - q;
	return textureLod(lattice, (q + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}
float fbm(vec2 p) { return vnoise(p) * 0.52 + vnoise(p * 2.13 + 5.0) * 0.28 + vnoise(p * 4.31 + 9.0) * 0.20; }
// Frost that has grown over a pane like ferns
float ferns(vec2 p) {
	float leaf = pow(1.0 - abs(fbm(p * 7.0) * 2.0 - 1.0), 4.0) * 0.6 + pow(1.0 - abs(fbm(p * 23.0 + 4.0) * 2.0 - 1.0), 3.0) * 0.4;
	return smoothstep(0.42, 0.75, fbm(p * 1.9 + 11.0) + leaf * 0.25) * leaf;
}
// Ice crystals that flash as the eye moves
float glints(vec3 w, vec3 view, float dist) {
	vec2 c = w.xz * 46.0 + w.y * 13.0;
	vec2 id = floor(c);
	float r = hash12(id);
	vec3 n = normalize(vec3(hash12(id + 3.0) - 0.5, 0.7, hash12(id + 9.0) - 0.5));
	float s = pow(max(dot(n, normalize(view + vec3(0.36, 0.5, 0.48))), 0.0), 90.0);
	return s * step(0.72, r) * smoothstep(0.45, 0.1, length(fract(c) - 0.5)) * smoothstep(16.0, 3.0, dist);
}
#endif
