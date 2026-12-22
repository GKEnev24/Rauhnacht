float hash12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// Whole numbers only: with rounding, neighbouring squares disagree about their shared corner and their edges show
float corner(ivec2 p) {
	uint h = uint(p.x) * 1597334673u ^ uint(p.y) * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xffffffu) / 16777215.0;
}
float vnoise(vec2 p) {
	vec2 q = floor(p), f = p - q;
	ivec2 i = ivec2(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(corner(i), corner(i + ivec2(1, 0)), f.x), mix(corner(i + ivec2(0, 1)), corner(i + ivec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.52 + vnoise(p * 2.13 + 5.0) * 0.28 + vnoise(p * 4.31 + 9.0) * 0.20; }
// Ice crystals that flash as the eye moves
float glints(vec3 w, vec3 view, float dist) {
	vec2 c = w.xz * 46.0 + w.y * 13.0;
	vec2 id = floor(c);
	float r = hash12(id);
	vec3 n = normalize(vec3(hash12(id + 3.0) - 0.5, 0.7, hash12(id + 9.0) - 0.5));
	float s = pow(max(dot(n, normalize(view + vec3(0.36, 0.5, 0.48))), 0.0), 90.0);
	return s * step(0.72, r) * smoothstep(0.45, 0.1, length(fract(c) - 0.5)) * smoothstep(16.0, 3.0, dist);
}
