shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float power = 5.0;

void vertex() {
	float h = clamp((VERTEX.y + 0.05) / 0.2, 0.0, 1.0);
	float t = TIME * 9.0 + MODEL_MATRIX[3].x * 5.0 + MODEL_MATRIX[3].z * 3.0;
	VERTEX.x += sin(t + h * 5.0) * 0.012 * h * h;
	VERTEX.z += cos(t * 0.83 + h * 4.0) * 0.012 * h * h;
	VERTEX.y *= 1.0 + 0.10 * sin(t * 1.3);
	UV.y = h;
}

void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.3);
	vec3 c = mix(vec3(1.0, 0.72, 0.30), vec3(1.0, 0.30, 0.06), UV.y);
	ALBEDO = c * power * f * (1.0 - 0.5 * UV.y);
}
