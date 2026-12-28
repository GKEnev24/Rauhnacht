shader_type canvas_item;
// The painted map (tools/draw_map.py) on pale paper, so that snow stays white: the colours sink into the grain, the pen's lines stand out, the lakes have ripples.
// Over all land that he has not seen lie great clouds, lit from the north-west; they drift slowly and cast their shadow on what he knows.
uniform vec2 span = vec2(1.0); // how many times the valley fits into this sheet
uniform float laid = 0.0;      // lies on another sheet: soft edges, not worn ones
uniform sampler2D seen : filter_linear, repeat_disable; // what he has been near enough to see, for the whole country
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);           // where this sheet lies on that one: corner and size
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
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

const float LAND = 30720.0; // metres across the whole country

// The clouds of tools/make_clouds.py, twice, so that nobody sees them repeat: whatever stands higher hides the other. Light and height.
vec2 billow(vec2 m) {
	m += (vec2(noise(m / 5200.0 + 7.0), noise(m / 5200.0 + 51.0)) - 0.5) * 1100.0;
	vec2 a = texture(clouds, (m + vec2(TIME * 11.0, TIME * 4.0)) / 9000.0).rg;
	vec2 b = texture(clouds, (m + vec2(TIME * 7.0, TIME * 6.0)) / 6700.0 + vec2(0.37, 0.61)).rg;
	return mix(a, b, smoothstep(-0.06, 0.06, b.g - a.g + (noise(m / 2600.0) - 0.55) * 0.9));
}

// How much cloud lies over a place: its edge is made of the billows themselves
float cover(vec2 m, float d) {
	float known = 0.0;
	for (int i = 0; i < 6; i++) {
		float t = float(i) * 1.0472;
		known += textureLod(seen, (m + vec2(cos(t), sin(t)) * 70.0) / LAND + 0.5, 0.0).r;
	}
	return smoothstep(0.36, 0.66, 1.0 - known / 6.0 + (d - 0.60) * 0.62) * veiled;
}

void fragment() {
	vec2 g = UV * span;
	vec3 t = texture(TEXTURE, UV).rgb;
	float l = dot(t, vec3(0.333)), around = dot(textureLod(TEXTURE, UV, 3.0).rgb, vec3(0.333));
	float grain = noise(g * 38.0) * 0.5 + noise(g * 170.0) * 0.3 + noise(g * 620.0) * 0.2;
	vec3 paper = mix(vec3(0.55, 0.55, 0.56), vec3(0.76, 0.75, 0.73), grain);
	vec3 c = mix(t, t * paper * 1.45, 0.45) * (1.0 - 0.45 * smoothstep(0.03, 0.25, around - l));
	float water = smoothstep(0.20, 0.32, t.b - t.r);
	float ripple = smoothstep(0.75, 1.0, sin(g.y * 520.0 + noise(g * 22.0) * 7.0)) * step(0.45, noise(g * vec2(30.0, 90.0)));
	c = mix(c, c * 1.25 + 0.05, ripple * water * 0.6);
	// Handled at the edges, folded twice
	vec2 e = min(UV, 1.0 - UV) * span;
	float worn = min(e.x, e.y) + (noise(g * 26.0) - 0.5) * 0.035;
	c *= mix(mix(0.38, 1.0, smoothstep(-0.01, 0.11, worn)), 1.0, laid);
	vec2 fold = abs(fract(UV * vec2(3.0, 2.0)) - 0.5);
	c *= 1.0 - (0.13 - 0.13 * laid) * max(smoothstep(0.493, 0.5, fold.x), smoothstep(0.495, 0.5, fold.y));
	// Where he has not been the clouds lie, and nobody sees through them
	if (veiled > 0.0) {
		vec2 m = (part.xy + UV * part.zw - 0.5) * LAND;
		vec2 d = billow(m);
		float over = cover(m, d.g);
		vec2 light = vec2(-0.75, -0.66);
		c *= 1.0 - 0.50 * cover(m + light * 170.0, billow(m + light * 170.0).g) * (1.0 - over);
		// White on the side of the sun, blue in the clefts between two heads
		vec3 cloud = mix(mix(vec3(0.44, 0.48, 0.58), vec3(0.74, 0.76, 0.80), smoothstep(0.0, 0.5, d.r)), vec3(0.97, 0.95, 0.91), smoothstep(0.40, 0.95, d.r)) * (0.95 + 0.07 * grain);
		c = mix(c, cloud * mix(0.80, 1.0, smoothstep(0.3, 1.0, over)), over);
	}
	COLOR = vec4(c, mix(1.0, smoothstep(0.0, 0.07, worn), laid));
	if (disc.z > 0.0) {
		COLOR.a *= 1.0 - smoothstep(disc.z - 2.5, disc.z - 1.0, distance(there, disc.xy));
		COLOR.rgb *= 1.0 - 0.35 * smoothstep(disc.z * 0.72, disc.z, distance(there, disc.xy));
	}
}
