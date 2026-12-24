shader_type spatial;
// Tallow and beeswax: light sinks in and comes out again elsewhere, so a burning candle is lit from within.
#include "common.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.80, 0.68, 0.46, 1.0);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	// Drops that ran down and set
	float run = vnoise(vec2((wpos.x + wpos.z) * 55.0, wpos.y * 7.0));
	ALBEDO = tint.rgb * (0.78 + 0.30 * run);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(run - 0.5, 0.0, 0.5 - run, 0.0)).xyz * 0.5);
	ROUGHNESS = 0.42;
	SPECULAR = 0.45;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float wrap = clamp((d + 0.65) / 1.65, 0.0, 1.0);
	// What went through the candle has turned red on the way; near the flame there is most of it
	float thin = clamp(0.35 - d * 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (wrap * vec3(0.36, 0.33, 0.30) + thin * vec3(0.55, 0.20, 0.06));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 40.0) * 0.12;
}
