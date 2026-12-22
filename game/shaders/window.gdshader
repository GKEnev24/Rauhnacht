shader_type spatial;
// A frosted pane with a hint of the room behind it. "lit" is driven per house.
instance uniform float lit = 0.0;
varying vec3 wpos;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float edge = fract(UV.x * 1.7 + 0.2) * 0.25;
	float frost = smoothstep(0.35, 1.0, h(floor(wpos.xy * 90.0 + wpos.z * 70.0)) * 0.35 + edge);
	float flick = 0.94 + 0.06 * sin(TIME * 7.0 + wpos.x * 3.0) * sin(TIME * 3.1 + wpos.z);
	float fall = 0.75 + 0.35 * sin(wpos.y * 2.1 + wpos.x);
	ALBEDO = mix(vec3(0.035, 0.05, 0.08), vec3(0.35, 0.42, 0.52), frost * 0.5) * (1.0 - lit * 0.7);
	ROUGHNESS = 0.15 + frost * 0.5;
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.43, 0.11) * lit * flick * fall * 1.35;
}
