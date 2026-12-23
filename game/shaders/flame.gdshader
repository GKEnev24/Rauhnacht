shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// Burning gas, simulated beforehand (tools/blender/fire.py) and played back on an upright card. What was filmed is how hot and thick
// the flame is; its colour is worked out here, as a black body from ember red to yellow white.
global uniform float wind_strength;
uniform sampler2D film : hint_default_black, filter_linear_mipmap, repeat_disable; // red: a torch, green: a wood fire
uniform float pyre = 0.0;
uniform float cold = 0.0; // 1 for the blue and green fires of the deep
uniform vec3 tint : source_color = vec3(1.0);
uniform float power = 1.0;
uniform float still = 0.0; // 1 under a roof
varying float seed;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(o, vec3(12.9898, 4.1414, 78.233))) * 43758.5453);
	vec3 to = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 across = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	// wind lays the tip over
	vec3 lean = vec3(1.0, 0.0, 0.3) * wind_strength * (1.0 - still) * 0.35 * VERTEX.y * VERTEX.y * across.y;
	vec3 at = o + right * VERTEX.x * across.x + vec3(0.0, VERTEX.y * across.y, 0.0) + lean;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

float shot(vec2 uv, float f) {
	f = mod(f, 64.0);
	vec2 cell = vec2(mod(f, 8.0), floor(f / 8.0));
	vec3 s = textureLod(film, (cell + clamp(uv, 0.004, 0.996)) / 8.0, 0.0).rgb;
	return mix(s.r, s.g, pyre);
}

void fragment() {
	vec2 uv = UV;
	if (seed > 0.5) uv.x = 1.0 - uv.x;
	float t = TIME * (26.0 + 6.0 * seed) + seed * 640.0;
	float f = floor(t);
	float h = mix(shot(uv, f), shot(uv, f + 1.0), t - f);
	h = pow(smoothstep(0.04, 1.0, h), 1.5);
	vec3 c = vec3(1.0, 0.10, 0.008) * smoothstep(0.0, 0.30, h) * 0.46
		+ vec3(1.0, 0.34, 0.045) * smoothstep(0.16, 0.80, h) * 0.62
		+ vec3(1.0, 0.62, 0.20) * smoothstep(0.62, 1.0, h) * 0.60;
	float l = dot(c, vec3(0.45, 0.45, 0.1));
	c = mix(c, l * tint * 1.6, cold);
	ALBEDO = c * power * 0.78;
	// Hot soot hides a little of what is behind it, so that a fire keeps its body against snow
	ALPHA = smoothstep(0.02, 0.45, h) * 0.80;
	PREMUL_ALPHA_FACTOR = 1.0;
}
