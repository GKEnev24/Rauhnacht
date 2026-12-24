shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, vertex_lighting, specular_disabled;
// Loose snow the wind drives along the ground: thin snaking streams a hand above it, none when the air is still.
#include "common.gdshaderinc"
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform float size = 1537.0;
global uniform float wind_strength;
varying vec3 wpos;

void vertex() {
	vec2 w = VERTEX.xz + NODE_POSITION_WORLD.xz;
	VERTEX.y = textureLod(height_tex, (w + size * 0.5) / size, 0.0).r + 0.20;
	NORMAL = vec3(0.0, 1.0, 0.0);
	wpos = vec3(w.x, VERTEX.y, w.y);
}

void fragment() {
	float dist = length(VERTEX);
	float blow = smoothstep(0.22, 1.15, wind_strength) * smoothstep(1.5, 5.0, dist) * smoothstep(37.0, 20.0, dist);
	if (blow < 0.01) discard;
	// Along the wind and across it; the streams wander sideways as they go
	vec2 q = vec2(dot(wpos.xz, vec2(0.970, 0.243)), dot(wpos.xz, vec2(-0.243, 0.970)));
	float t = TIME;
	q.y += (vnoise(vec2(q.x * 0.11 - t * 0.35, q.y * 0.05)) - 0.5) * 5.0 + (vnoise(vec2(q.x * 0.5 - t * 1.6, q.y * 0.3)) - 0.5) * 0.7;
	float stream = vnoise(vec2(q.x * 0.10 - t * 0.75, q.y * 0.85)) * 0.6 + vnoise(vec2(q.x * 0.24 - t * 1.9, q.y * 2.3 + 7.0)) * 0.4;
	float grain = vnoise(vec2(q.x * 1.3 - t * 8.5, q.y * 9.0));
	float a = smoothstep(0.50, 0.80, stream + (grain - 0.5) * 0.22) * (0.45 + 0.55 * grain);
	// Under the firs the wind does not reach the ground
	a *= 1.0 - 0.75 * textureLod(mask_tex, (wpos.xz + size * 0.5) / size, 0.0).g;
	ALBEDO = vec3(0.72, 0.76, 0.82);
	ROUGHNESS = 1.0;
	ALPHA = clamp(a * blow * 0.62, 0.0, 0.7);
}
