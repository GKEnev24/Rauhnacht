shader_type canvas_item;
// The painted map (tools/draw_map.py) on old paper: the colours sink into the grain, the pen's lines stand out, the lakes have ripples.
uniform vec2 span = vec2(1.0); // how many times the valley fits into this sheet
uniform float laid = 0.0;      // lies on another sheet: soft edges, not worn ones
uniform sampler2D seen : filter_linear, repeat_disable; // what he has been near enough to see, for the whole country
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);           // where this sheet lies on that one: corner and size
uniform float veiled = 0.0;
uniform vec3 disc = vec3(0.0);                          // cut round: middle and radius on the screen; none if the radius is 0
varying vec2 there;

void vertex() {
	there = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

global uniform sampler2D lattice : filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 q = floor(p), f = p - q;
	return textureLod(lattice, (q + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}

void fragment() {
	vec2 g = UV * span;
	vec3 t = texture(TEXTURE, UV).rgb;
	float l = dot(t, vec3(0.333)), around = dot(textureLod(TEXTURE, UV, 3.0).rgb, vec3(0.333));
	float grain = noise(g * 38.0) * 0.5 + noise(g * 170.0) * 0.3 + noise(g * 620.0) * 0.2;
	vec3 paper = mix(vec3(0.60, 0.50, 0.35), vec3(0.80, 0.71, 0.54), grain);
	vec3 c = mix(t, t * paper * 1.45, 0.45) * (1.0 - 0.45 * smoothstep(0.03, 0.25, around - l));
	float water = smoothstep(0.20, 0.32, t.b - t.r);
	float ripple = smoothstep(0.75, 1.0, sin(g.y * 520.0 + noise(g * 22.0) * 7.0)) * step(0.45, noise(g * vec2(30.0, 90.0)));
	c = mix(c, c * 1.25 + 0.05, ripple * water * 0.6);
	// Where he has not been, nobody has drawn anything yet
	vec2 s = part.xy + UV * part.zw;
	vec2 metres = s * vec2(10240.0, 30720.0);
	float ragged = noise(metres / 95.0) * 0.6 + noise(metres / 31.0) * 0.4 - 0.5;
	float known = mix(1.0, smoothstep(0.36, 0.60, texture(seen, s).r + ragged * 0.42), veiled);
	vec3 blank = mix(vec3(0.63, 0.53, 0.37), vec3(0.76, 0.67, 0.50), noise(metres / 260.0) * 0.6 + noise(metres / 40.0) * 0.25 + grain * 0.15);
	c = mix(blank, c, known);
	c *= 1.0 - 0.22 * known * (1.0 - known) * 4.0;
	// Handled at the edges, folded twice
	vec2 e = min(UV, 1.0 - UV) * span;
	float worn = min(e.x, e.y) + (noise(g * 26.0) - 0.5) * 0.035;
	c *= mix(mix(0.38, 1.0, smoothstep(-0.01, 0.11, worn)), 1.0, laid);
	vec2 fold = abs(fract(UV * vec2(3.0, 2.0)) - 0.5);
	c *= 1.0 - (0.13 - 0.13 * laid) * max(smoothstep(0.493, 0.5, fold.x), smoothstep(0.495, 0.5, fold.y));
	COLOR = vec4(c, mix(1.0, smoothstep(0.0, 0.07, worn) * known, laid));
	if (disc.z > 0.0) {
		COLOR.a *= 1.0 - smoothstep(disc.z - 2.5, disc.z - 1.0, distance(there, disc.xy));
		COLOR.rgb *= 1.0 - 0.35 * smoothstep(disc.z * 0.72, disc.z, distance(there, disc.xy));
	}
}
