shader_type spatial;
// The dog's skin and the short hair on face and paws; what is longer stands on it in dog_hair.gdshader.
#include "dog.gdshaderinc"

void fragment() {
	vec2 id;
	float off;
	strands(id, off);
	float near = clamp(1.4 + VERTEX.z * 0.25, 0.0, 1.0);
	// Short hair lies in fine strokes along the body, down the legs
	float leg = smoothstep(0.36, 0.28, at.y);
	vec2 lie = mix(vec2(at.y + at.x * 0.8, at.z), vec2(at.z + at.x, at.y), leg);
	float stroke = vnoise(lie * vec2(900.0, 130.0)) * 0.6 + vnoise(lie * vec2(1700.0, 260.0)) * 0.4;
	float band = mix(0.5, stroke, near);
	vec4 made = texture(paint_c, UV);
	vec3 c = dye(made, band);
	float deep = smoothstep(0.10, 0.45, paint.r);
	float wet = max(paint.g, bare(made.rgb));
	c *= mix(0.72 + 0.50 * stroke, 1.0, wet) * mix(1.0, 0.45, deep); // dark between the hairs
	NORMAL_MAP = texture(paint_n, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.2, 0.5, deep);
	vec3 tilt = (vec3(vnoise(lie * vec2(900.0, 130.0) + 3.0), stroke, 0.5) - 0.5) * 0.22 * near * (1.0 - wet);
	tilt += (vec3(vnoise(at.zy * 900.0), vnoise(at.xy * 900.0), 0.5) - 0.5) * 0.45 * paint.g * near; // the grain of the nose
	NORMAL = normalize(NORMAL + tilt);
	ALBEDO = c;
	ROUGHNESS = mix(0.72, 0.30, wet);
	SPECULAR = mix(0.30, 0.45, wet);
	RIM = 0.15 * (1.0 - wet);
	RIM_TINT = 0.7;
}
