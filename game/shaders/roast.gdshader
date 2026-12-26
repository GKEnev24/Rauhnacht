shader_type spatial;
// Meat or fish over the flames: wet and red, then brown with running fat, then black. The side that hangs lowest is always a little ahead.
#include "common.gdshaderinc"
uniform float done = 0.0;
uniform vec3 raw : source_color = vec3(0.42, 0.07, 0.06);
uniform vec3 fat : source_color = vec3(0.80, 0.68, 0.58);
uniform float skin = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	// Muscle and sinew, drawing together as it cooks
	float lump = fbm(vec2(VERTEX.z * 26.0 + VERTEX.x * 18.0, VERTEX.y * 24.0 - VERTEX.x * 9.0)) - 0.5;
	VERTEX += NORMAL * (1.0 - skin * 0.85) * (lump * 0.030 - 0.006 * smoothstep(0.3, 1.0, done));
}

void fragment() {
	float n = fbm(at.xz * 34.0 + at.y * 21.0);
	float grain = fbm(vec2(at.z * 22.0, atan(at.x, at.y) * 9.0));
	float heat = done + (n - 0.5) * 0.35;
	vec3 flesh = mix(raw, fat, smoothstep(0.52, 0.74, grain) * (0.55 - skin * 0.2));
	// Scales
	float scale = abs(fract(at.z * 95.0 + fract(floor(at.y * 80.0) * 0.5)) - 0.5);
	flesh *= 1.0 - skin * 0.35 * smoothstep(0.30, 0.5, scale);
	vec3 brown = mix(vec3(0.33, 0.13, 0.035), vec3(0.62, 0.33, 0.10), grain);
	vec3 c = mix(flesh, mix(flesh, vec3(0.62, 0.42, 0.30), 0.75), smoothstep(0.12, 0.42, heat));
	c = mix(c, brown, smoothstep(0.42, 0.80, heat));
	c = mix(c, vec3(0.025, 0.020, 0.018), smoothstep(0.92, 1.22, heat));
	float run = smoothstep(0.55, 0.70, vnoise(vec2(at.x * 60.0 + at.y * 60.0, at.z * 30.0 - TIME * 0.35)));
	float wet = smoothstep(0.35, 0.65, done) * smoothstep(1.15, 0.95, done);
	// It hangs a hand's breadth from the flames, whose light would bleach a true brown
	ALBEDO = c * mix(0.55, 0.20, smoothstep(0.10, 0.75, heat));
	EMISSION = vec3(1.0, 0.25, 0.03) * smoothstep(1.02, 1.30, heat) * smoothstep(0.62, 0.8, vnoise(at.xz * 90.0 + TIME * 0.7)) * 1.4;
	ROUGHNESS = mix(mix(0.42, 0.62, smoothstep(0.1, 0.4, done)), 0.18, run * wet);
	SPECULAR = 0.5;
}
