shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// The horses of the Wild Hunt: mane and tail torn by the wind, the hide going to smoke at the back. Bones move them (steed.gd); where a
// point lies on the standing horse is in UV2 = (forward, up) and CUSTOM0 = (across, along a hair).
#include "common.gdshaderinc"
uniform int part = 0; // 0 hide, 1 mane and tail
uniform vec3 coat : source_color = vec3(0.030, 0.032, 0.038);
uniform vec3 cold : source_color = vec3(0.30, 0.48, 0.78);
instance uniform float moving = 0.0;
instance uniform float beat = 0.0;
instance uniform float fade = 0.0; // 1: only smoke
varying vec3 at;
varying float loose;
varying float shade;

void vertex() {
	at = vec3(CUSTOM0.x, 1.0 - UV2.y, -UV2.x);
	loose = part == 1 ? COLOR.r : 0.0;
	shade = COLOR.a;
	float wave = sin(beat * 1.0 + at.y * 7.0 + at.x * 21.0) * 0.5 + sin(TIME * 7.3 + at.y * 11.0) * 0.5;
	float mane = step(at.z, 0.0);
	VERTEX.z -= loose * moving * 0.30 * mane + loose * wave * 0.05;
	VERTEX.y += loose * moving * (0.24 + wave * 0.07) * mane;
	VERTEX.x += loose * wave * 0.045;
}

void fragment() {
	float hair = vnoise(vec2(at.x * 90.0 + at.y * 60.0, at.z * 26.0)) * 0.6 + vnoise(vec2(at.x * 260.0 + at.y * 190.0, at.z * 80.0)) * 0.4;
	float rib = smoothstep(0.0, 0.30, at.z + 0.30) * smoothstep(0.35, 0.0, at.z);
	ALBEDO = mix(coat, vec3(0.10, 0.11, 0.13), loose * 0.35) * (0.55 + 0.75 * hair) * shade * (1.0 + rib * 0.4);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// Eyes and breath burn cold
	float eye = smoothstep(0.022, 0.012, length(vec2(at.z + 1.237, at.y - 1.876))) * step(0.05, abs(at.x)) * float(part == 0);
	EMISSION = cold * (rim * 0.10 * shade + eye * 9.0) + cold * fade * 0.12;
	ROUGHNESS = mix(0.52, 0.82, hair);
	SPECULAR = 0.45;
	// Rump, tail and hooves are only half there
	float ragged = vnoise(vec2(at.z * 17.0 + TIME * 1.7, at.y * 15.0 - TIME * 0.6)) * 0.6 + vnoise(vec2(at.x * 60.0 + at.z * 47.0, at.y * 52.0)) * 0.4;
	float gone = max(smoothstep(0.45, 1.25, at.z) * 0.50, smoothstep(0.30, 0.0, at.y) * 0.45) + loose * 0.30 + fade * 1.1;
	ALPHA = step(gone, ragged + 0.12);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
