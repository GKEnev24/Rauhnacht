shader_type spatial;
render_mode cull_disabled, unshaded;
// Only ever drawn into shadow maps: the light version of a fir, without any of the dressing.
global uniform float wind_strength;
uniform sampler2D albedo_tex : filter_linear_mipmap, repeat_disable;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = TIME * (0.9 + wind_strength);
	float bend = (sin(t * 0.8 + root.x * 0.05 + root.z * 0.04) * 0.5 + 0.7) * wind_strength * VERTEX.y * VERTEX.y * 0.0011;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(bend, 0.0, bend * 0.3);
}
void fragment() {
	ALPHA = texture(albedo_tex, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.3;
}
