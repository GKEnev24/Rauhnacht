// The lie of the land for every shader that needs it: the valley with a sample a metre, and the country round it with one every eight,
// read on a smooth curve and roughened with small shapes. terrain.gd works out the very same numbers for whoever walks there.
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D road_tex : filter_linear, repeat_disable; // metres from the middle of the nearest road: with a sign for left and right of it, and without
uniform sampler2D wide_tex : filter_linear, repeat_disable;
uniform sampler2D wide_mask : filter_linear, repeat_disable; // road with a sign, forest, water and crags, road without a sign
uniform sampler2D detail_tex : filter_linear, repeat_enable;
uniform float size = 1537.0;
const vec2 WIDE = vec2(3841.0, 3841.0);
const vec2 LIMIT = vec2(15360.0, 15360.0);

// How far outside the valley
float beyond(vec2 w) { return max(abs(w.x), abs(w.y)) - 768.0; }
// Past the last crest the country is its own mirror image: nobody gets there, but one can see it
vec2 fold(vec2 w) { return sign(w) * (LIMIT - abs(LIMIT - abs(w))); }
vec2 wide_uv(vec2 w) { return ((fold(w) + LIMIT) / 8.0 + 0.5) / WIDE; }
float wide_smooth(vec2 w) {
	vec2 c = (fold(w) + LIMIT) / 8.0, i = floor(c), f = c - i;
	vec2 a = f * f, b = a * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * a + 3.0 * b) / 6.0, w3 = b / 6.0, w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1, g1 = w2 + w3;
	vec2 h0 = (i - 0.5 + w1 / g0) / WIDE, h1 = (i + 1.5 + w3 / g1) / WIDE;
	return mix(mix(textureLod(wide_tex, vec2(h1.x, h1.y), 0.0).r, textureLod(wide_tex, vec2(h0.x, h1.y), 0.0).r, g0.x),
		mix(textureLod(wide_tex, vec2(h1.x, h0.y), 0.0).r, textureLod(wide_tex, vec2(h0.x, h0.y), 0.0).r, g0.x), g0.y);
}
float wide_height(vec2 w) {
	vec2 k = textureLod(wide_mask, wide_uv(w), 0.0).ba;
	float rough_ = (0.9 + 13.0 * max(k.x * 2.0 - 1.01, 0.0)) * smoothstep(0.30, 0.49, k.x) * (0.08 + 0.92 * smoothstep(0.06, 0.28, k.y));
	return wide_smooth(w) + textureLod(detail_tex, w / 512.0, 0.0).r * rough_;
}
const float SEAM = 32.0; // as in terrain.gd
float height(vec2 w) {
	float a = beyond(w);
	float v = a < SEAM ? textureLod(height_tex, (w + size * 0.5) / size, 0.0).r : 0.0;
	return a <= 0.0 ? v : mix(v, wide_height(w), smoothstep(0.0, SEAM, a));
}
// Trodden, shaded by trees, near water
vec3 ways(vec2 w) {
	if (beyond(w) <= 0.0) return textureLod(mask_tex, (w + size * 0.5) / size, 0.0).rgb;
	vec4 k = textureLod(wide_mask, wide_uv(w), 0.0);
	return vec3(0.0, smoothstep(0.25, 0.75, k.g), clamp(1.0 - k.b * 2.0, 0.0, 1.0));
}
vec2 road_at(vec2 w) {
	if (beyond(w) <= 0.0) return textureLod(road_tex, (w + size * 0.5) / size, 0.0).rg;
	vec4 k = textureLod(wide_mask, wide_uv(w), 0.0);
	float d = k.a * 63.75, s = (k.r * 255.0 - 128.0) * 0.5;
	// Straight between two samples the bare distance cannot reach nought in the middle of a road, so there it is not asked
	return vec2(s, d - abs(s) > 5.5 ? d : abs(s));
}
