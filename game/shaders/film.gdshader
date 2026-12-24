shader_type canvas_item;
// The last thing before the eye: a lens. Fine detail is brought back after the edges were smoothed, corners fall off, film has grain,
// and in a blizzard frost creeps in from the edges of the picture.
#include "common.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float frost = 0.0;
// Where the moon stands in the picture, and how strongly its light falls between the trees
uniform vec3 moon = vec3(0.5, 0.5, 0.0);
uniform vec3 moon_c : source_color = vec3(0.6, 0.72, 0.95);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 n = textureLod(screen, SCREEN_UV + vec2(0.0, -px.y), 0.0).rgb, s = textureLod(screen, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
	vec3 e = textureLod(screen, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb, w = textureLod(screen, SCREEN_UV - vec2(px.x, 0.0), 0.0).rgb;
	// Contrast adaptive: strong where the picture is soft, held back where it is already hard
	vec3 lo = min(c, min(min(n, s), min(e, w))), hi = max(c, max(max(n, s), max(e, w)));
	vec3 k = sqrt(clamp(min(lo, 1.0 - hi) / max(hi, vec3(0.001)), 0.0, 1.0)) * -0.15;
	c = clamp((c + (n + s + e + w) * k) / (1.0 + 4.0 * k), 0.0, 1.0);
	if (moon.z > 0.01) {
		// Walk from here to the moon: every open bit of bright sky on the way throws a beam this far
		vec2 way = (moon.xy - SCREEN_UV) / 14.0;
		float wide = px.y / px.x, beam = 0.0, left = 1.0;
		vec2 p = SCREEN_UV + way * hash12(FRAGCOORD.xy + fract(TIME) * 61.0);
		for (int i = 0; i < 14; i++) {
			vec2 off = (p - moon.xy) * vec2(wide, 1.0);
			float open = step(0.0, min(min(p.x, p.y), min(1.0 - p.x, 1.0 - p.y)));
			beam += smoothstep(0.30, 0.85, dot(textureLod(screen, p, 0.0).rgb, vec3(0.3, 0.6, 0.1))) * exp(-dot(off, off) * 16.0) * open;
			p += way;
		}
		c += moon_c * beam / 14.0 * moon.z * 0.75 * (1.0 - c);
	}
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
