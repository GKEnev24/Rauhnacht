shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Falling snow. Light goes through a flake from every side, so it turns gold as it passes a torch, and it blinks as it tumbles.
uniform float tall = 0.0; // 1 for the streaks of a storm, which lie along their flight
// The roofs near by, under which none falls: out of the world into the house, half its size and the height of its walls, and that of its roof
uniform int roofed = 0;
uniform mat4 roofs[8];
uniform vec4 halls[8];
varying flat float own;
varying flat float near;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.61803);
	vec3 at = MODEL_MATRIX[3].xyz, to_eye = CAMERA_POSITION_WORLD - at;
	near = length(to_eye);
	vec3 up = tall > 0.5 ? normalize(MODEL_MATRIX[1].xyz) : INV_VIEW_MATRIX[1].xyz;
	vec3 side = tall > 0.5 ? normalize(cross(up, to_eye)) : INV_VIEW_MATRIX[0].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	for (int i = 0; i < roofed; i++) {
		vec3 q = (roofs[i] * vec4(at, 1.0)).xyz;
		if (abs(q.x) < halls[i].x && abs(q.z) < halls[i].z && q.y < halls[i].y + (1.0 - abs(q.z) / halls[i].z) * halls[i].w) {
			s = 0.0;
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(at + (side * VERTEX.x + up * VERTEX.y) * s, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	float shape = smoothstep(1.0, 0.15, r);
	if (tall < 0.5 && near < 5.0) {
		// Close by it is a star with six arms
		float a = atan(u.y, u.x) + own * 6.28 + TIME * (own - 0.5) * 2.0;
		float arm = pow(abs(cos(a * 3.0)), 6.0);
		shape = mix(shape, smoothstep(0.95, 0.5, r / (0.42 + 0.58 * arm)), smoothstep(5.0, 2.5, near) * 0.8);
	}
	float blink = 0.62 + 0.38 * sin(TIME * (2.0 + own * 5.0) + own * 40.0);
	ALBEDO = vec3(0.80, 0.85, 0.94);
	EMISSION = vec3(0.13, 0.15, 0.19) * blink;
	ROUGHNESS = 1.0;
	ALPHA = shape * 0.85 * smoothstep(0.6 + tall * 1.2, 2.2 + tall * 4.0, near);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.34;
}
