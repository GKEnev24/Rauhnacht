// Wet eyes: a wide pupil in the dark, an iris lit from within, a white that is not white, the shadow of the lid.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 glow = vec3(0.0);
const float IRIS = 0.114;

void fragment() {
	vec2 c = UV.x > 0.5 ? vec2(0.705, 0.295) : vec2(0.293, 0.702);
	vec2 d = (UV - c) / IRIS;
	float r = length(d);
	float open = 0.40;
	float ri = r < open ? r / open * 0.24 : mix(0.30, 1.0, (r - open) / (1.0 - open));
	vec3 iris = texture(albedo_tex, c + d / max(r, 0.001) * min(ri, 1.0) * IRIS).rgb;
	float g = dot(iris, vec3(0.3, 0.55, 0.15));
	iris = mix(vec3(g), iris, 0.55) * mix(1.7, 0.62, smoothstep(0.02, 0.16, g));
	// light from above gathers in the lower half of the iris
	iris *= 0.55 + 0.75 * smoothstep(-0.7, 0.9, d.y);
	iris *= mix(1.0, 0.28, smoothstep(0.72, 1.0, r));
	iris *= smoothstep(open - 0.06, open + 0.05, r);
	vec3 white = texture(albedo_tex, UV).rgb;
	white = mix(vec3(dot(white, vec3(0.33))), white, 1.25) * vec3(0.66, 0.61, 0.57);
	white *= mix(vec3(1.0), vec3(0.62, 0.42, 0.36), smoothstep(1.35, 2.3, r));
	vec3 a = mix(iris, white, smoothstep(0.94, 1.06, r));
	float lid = smoothstep(0.35, -0.95, d.y) * 0.72 + smoothstep(0.9, 1.5, d.y) * 0.25;
	a *= 1.0 - lid;
	ALBEDO = a;
	// What burns in them burns behind the iris, and wets the white a little
	EMISSION = glow * (smoothstep(open - 0.08, open + 0.12, r) * smoothstep(1.05, 0.62, r) * (0.35 + 2.2 * g) + 0.012) * (1.0 - lid * 0.5);
	AO = 1.0 - lid * 0.8;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = mix(0.04, 0.16, smoothstep(0.9, 1.2, r));
	SPECULAR = 0.55 * (1.0 - lid * 0.6);
	{
		vec3 c_ = ALBEDO, slope_ = vec3(0.0), fire_ = EMISSION;
		float rough_ = ROUGHNESS;
		own(c_, rough_, slope_, fire_, vec3(UV, 0.0), vec2(vec3(UV, 0.0).x + vec3(UV, 0.0).z * 0.7, vec3(UV, 0.0).y + vec3(UV, 0.0).z * 0.4), clamp(1.6 + VERTEX.z * 0.30, 0.0, 1.0));
		ALBEDO = max(c_, vec3(0.0));
		ROUGHNESS = clamp(rough_, 0.04, 1.0);
		EMISSION = fire_;
		NORMAL = normalize(NORMAL + slope_);
	}
}
