shader_type canvas_item;
// The face of the clock by which he waits: a rim of worn brass, round it the sky of every hour of the day with noon at the top, and enamel with fine cracks.
uniform float pointed = 12.0; // the hour that the hand shows: its piece of sky is lit
global uniform sampler2D lattice : filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 q = floor(p), f = p - q;
	return textureLod(lattice, (q + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}

vec3 sky(float h) {
	vec3 night = vec3(0.022, 0.040, 0.115);
	vec3 c = mix(night, vec3(0.86, 0.47, 0.38), smoothstep(5.2, 7.0, h));
	c = mix(c, vec3(0.46, 0.68, 0.90), smoothstep(7.0, 9.2, h));
	c = mix(c, vec3(0.98, 0.70, 0.34), smoothstep(13.4, 15.6, h));
	c = mix(c, vec3(0.50, 0.21, 0.36), smoothstep(16.0, 17.6, h));
	return mix(c, night, smoothstep(17.6, 19.4, h));
}

// A round rod of brass between two radii, lit from the upper left
vec3 brass(vec2 p, float r, float from, float to) {
	float k = clamp((r - from) / (to - from), 0.0, 1.0) * 2.0 - 1.0;
	vec3 n = normalize(vec3(p / max(r, 0.001) * k, sqrt(max(1.0 - k * k, 0.0)) + 0.25));
	float l = max(dot(n, normalize(vec3(-0.5, -0.7, 0.55))), 0.0);
	float worn = noise(p * 34.0) * 0.6 + noise(p * 120.0) * 0.4;
	return mix(vec3(0.13, 0.075, 0.03), vec3(0.72, 0.50, 0.24), l * (0.65 + 0.5 * worn)) + vec3(1.0, 0.86, 0.58) * pow(l, 14.0) * 0.65;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.25; // 1 is the outer edge of the rim
	float r = length(p), e = fwidth(r);
	float h = mod(12.0 + atan(p.x, -p.y) / TAU * 24.0, 24.0);
	// Enamel, darker towards its edge
	float stain = noise(p * 5.0 + 3.0) * 0.6 + noise(p * 17.0) * 0.4;
	vec3 c = mix(vec3(0.90, 0.85, 0.72), vec3(0.70, 0.60, 0.43), smoothstep(0.15, 0.80, r) * 0.55 + (stain - 0.5) * 0.35);
	float crack = abs(noise(p * 6.0 + vec2(noise(p * 14.0), noise(p * 14.0 + 9.0)) * 0.7) - 0.5);
	c *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.012, crack)) * smoothstep(0.35, 0.60, noise(p * 2.3 + 20.0));
	c *= 1.0 - 0.45 * smoothstep(0.64, 0.745, r); // the rim throws its shadow on it
	// The sky
	vec3 s = sky(h);
	float dark = 1.0 - smoothstep(0.05, 0.40, dot(s, vec3(0.333)));
	vec2 cell = vec2(h * 5.0, (r - 0.76) * 60.0);
	vec2 at = floor(cell), in_ = fract(cell) - 0.5;
	float star = textureLod(lattice, (at + 0.5) / 256.0, 0.0).r;
	s += dark * step(0.72, star) * smoothstep(0.32, 0.0, length(in_)) * (0.6 + 0.4 * sin(TIME * 2.0 + star * 90.0));
	float away = abs(mod(h - pointed + 12.0, 24.0) - 12.0);
	s = s * (0.70 + 0.55 * exp(-away * away * 0.9)) * (0.92 + 0.16 * noise(p * 22.0));
	c = mix(c, s, smoothstep(-e, e, r - 0.765));
	// Three rods of brass: between enamel and sky, outside it, and in the middle of the rim
	c = mix(c, brass(p, r, 0.742, 0.772), smoothstep(-e, e, r - 0.742) * smoothstep(e, -e, r - 0.772));
	c = mix(c, brass(p, r, 0.888, 1.0), smoothstep(-e, e, r - 0.888));
	c *= 1.0 - 0.5 * smoothstep(0.012, 0.0, abs(r - 0.922));
	float shade = (1.0 - smoothstep(0.96, 1.22, length(p - vec2(0.02, 0.045)))) * 0.75;
	float solid = smoothstep(e, -e, r - 1.0);
	COLOR = vec4(c * solid, mix(shade, 1.0, solid) * COLOR.a);
}
