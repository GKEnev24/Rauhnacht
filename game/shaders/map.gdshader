shader_type canvas_item;
// The valley's height picture redrawn as ink on old paper: washes for the slopes, stipple for the woods, a blue wash for the lake.
global uniform sampler2D lattice : filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 q = floor(p), f = p - q;
	return textureLod(lattice, (q + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}

void fragment() {
	vec3 t = texture(TEXTURE, UV).rgb, soft = textureLod(TEXTURE, UV, 3.0).rgb;
	float l = dot(t, vec3(0.333)), around = dot(soft, vec3(0.333));
	// The small copies of a compressed picture are all blocks: the shore is read from the picture itself, a few times
	vec3 near = t;
	for (int i = 0; i < 8; i++) {
		near += texture(TEXTURE, UV + vec2(cos(float(i) * 0.785), sin(float(i) * 0.785)) * 0.0022).rgb;
	}
	float water = smoothstep(0.075, 0.125, (near.b - near.r) / 9.0);
	float grain = noise(UV * 38.0) * 0.5 + noise(UV * 170.0) * 0.3 + noise(UV * 620.0) * 0.2;
	vec3 paper = mix(vec3(0.60, 0.50, 0.35), vec3(0.80, 0.71, 0.54), grain);
	// Darker than its surroundings: a line of the pen. Dark altogether: a wash
	float pen = smoothstep(0.02, 0.22, around - l), wash = 1.0 - smoothstep(0.12, 0.72, l);
	vec3 c = paper * mix(vec3(1.0), vec3(0.42, 0.35, 0.28), clamp(wash * 0.62 + pen * 0.55, 0.0, 0.9));
	float shore = smoothstep(0.0, 0.5, water) * (1.0 - smoothstep(0.5, 1.0, water));
	float ripple = smoothstep(0.75, 1.0, sin(UV.y * 520.0 + noise(UV * 22.0) * 7.0)) * step(0.45, noise(UV * vec2(30.0, 90.0)));
	c = mix(c, paper * vec3(0.52, 0.64, 0.68) * (1.0 - ripple * 0.22), water);
	c *= 1.0 - shore * 0.45;
	// Handled at the edges, folded twice
	vec2 e = min(UV, 1.0 - UV);
	float worn = min(e.x, e.y) + (noise(UV * 26.0) - 0.5) * 0.035;
	c *= mix(0.38, 1.0, smoothstep(-0.01, 0.11, worn));
	vec2 fold = abs(fract(UV * vec2(3.0, 2.0)) - 0.5);
	c *= 1.0 - 0.13 * max(smoothstep(0.493, 0.5, fold.x), smoothstep(0.495, 0.5, fold.y));
	COLOR = vec4(c, 1.0);
}
