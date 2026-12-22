shader_type spatial;
// Fairy lights, the tree-top star and eye highlights.
uniform vec3 tint : source_color = vec3(1.0);
uniform float power = 5.0;
uniform float twinkle = 0.0;
instance uniform float lit = 0.0;
varying float phase;

void vertex() { phase = dot(floor((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * 4.0), vec3(1.7, 2.3, 3.1)); }

void fragment() {
	float k = 1.0 - twinkle * (0.5 + 0.5 * sin(TIME * 2.2 + phase));
	ALBEDO = tint * mix(0.35, 1.0, lit);
	ROUGHNESS = 0.2;
	EMISSION = tint * lit * power * k;
}
