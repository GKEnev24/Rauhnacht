shader_type canvas_item;
// Behind an open menu the game goes out of focus and dark. The node's alpha says how far.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	float a = COLOR.a;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float t = float(i) * 0.785;
		c += textureLod(screen, SCREEN_UV + vec2(cos(t), sin(t)) * SCREEN_PIXEL_SIZE * 14.0 * a, a * 4.0).rgb;
	}
	vec2 v = UV - 0.5;
	COLOR = vec4(mix(c / 8.0, COLOR.rgb, a * mix(0.86, 1.0, smoothstep(0.1, 0.5, dot(v, v) * 2.0))), 1.0);
}
