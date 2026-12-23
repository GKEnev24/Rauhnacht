shader_type canvas_item;
// The last thing before the eye: a lens. Fine detail is brought back after the edges were smoothed, corners fall off, film has grain,
// and in a blizzard frost creeps in from the edges of the picture.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float frost = 0.0;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 n = textureLod(screen, SCREEN_UV + vec2(0.0, -px.y), 0.0).rgb, s = textureLod(screen, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
	vec3 e = textureLod(screen, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb, w = textureLod(screen, SCREEN_UV - vec2(px.x, 0.0), 0.0).rgb;
	// Contrast adaptive: strong where the picture is soft, held back where it is already hard
	vec3 lo = min(c, min(min(n, s), min(e, w))), hi = max(c, max(max(n, s), max(e, w)));
	vec3 k = sqrt(clamp(min(lo, 1.0 - hi) / max(hi, vec3(0.001)), 0.0, 1.0)) * -0.15;
	c = clamp((c + (n + s + e + w) * k) / (1.0 + 4.0 * k), 0.0, 1.0);
	vec2 u = SCREEN_UV * 2.0 - 1.0;
	float r = dot(u, u);
	c *= 1.0 - 0.17 * smoothstep(0.5, 2.0, r);
	if (frost > 0.01) {
		vec2 a = vec2(u.x / px.y * px.x, u.y);
		float fern = abs(fbm(a * 9.0) - 0.5) * 2.0 * 0.5 + fbm(a * 31.0) * 0.5;
		float rim = smoothstep(1.25, 2.1, r + (fern - 0.5) * 0.9) * frost;
		c = mix(c, vec3(0.50, 0.57, 0.66) * (0.35 + 0.65 * dot(c, vec3(0.4)) + 0.25 * fern), rim * 0.55);
	}
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	c += (hash12(floor(FRAGCOORD.xy) + fract(TIME * 7.3) * 311.0) - 0.5) * 0.022 * (1.0 - lum);
	COLOR = vec4(c, 1.0);
}
