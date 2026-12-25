// An icon as a small thing made of something: its height is worked out from its outline, and a lamp stands at the upper left.
float shape(sampler2D t, vec2 uv) {
	return textureLod(t, uv, 1.0).a * 0.30 + textureLod(t, uv, 2.0).a * 0.30 + textureLod(t, uv, 3.0).a * 0.40;
}

void fragment() {
	vec2 e = vec2(1.6) / vec2(textureSize(TEXTURE, 0));
	float cover = texture(TEXTURE, UV).a, h = shape(TEXTURE, UV);
	vec2 slope = vec2(shape(TEXTURE, UV + vec2(e.x, 0.0)) - shape(TEXTURE, UV - vec2(e.x, 0.0)), shape(TEXTURE, UV + vec2(0.0, e.y)) - shape(TEXTURE, UV - vec2(0.0, e.y)));
	// How broad the thing is here: 0 a thin rod, 1 the middle of something wide
	float broad = smoothstep(0.42, 0.86, textureLod(TEXTURE, UV, 4.0).a);
	vec3 c = vec3(0.7);
	float gloss = 0.3, metal = 0.0;
	vec3 light = vec3(0.0);
	stuff(UV, h, broad, c, slope, gloss, metal, light);
	vec3 n = normalize(vec3(-slope * 2.6, 1.0));
	vec3 lamp = normalize(vec3(-0.50, -0.72, 0.62));
	float d = clamp(dot(n, lamp), 0.0, 1.0), s = pow(clamp(dot(n, normalize(lamp + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), mix(8.0, 70.0, gloss));
	// Metal mirrors a bright sky above and dark ground below
	float sky = smoothstep(-0.35, 0.55, -n.y + n.x * -0.3);
	vec3 lit = c * mix(0.42 + 0.95 * d, 0.40 + 1.15 * sky, metal) + mix(vec3(1.0), c * 1.5, metal) * s * (0.15 + 0.85 * gloss);
	lit *= mix(0.80, 1.32, smoothstep(0.30, 0.72, h)); // shade along the rim
	COLOR = vec4(clamp(lit + light, 0.0, 1.0), cover);
}
