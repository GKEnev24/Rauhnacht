shader_type spatial;
render_mode shadows_disabled, specular_disabled;
// The Alps beyond the valley: rock and snow by moonlight.
#include "common.gdshaderinc"
#include "land.gdshaderinc"
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

float coarse(vec2 w) { return textureLod(wide_tex, wide_uv(w), 0.0).r; }

void vertex() {
	vec2 w = VERTEX.xz + NODE_POSITION_WORLD.xz;
	// Under the ground that is drawn in full near by it lies deeper, and comes up where that ends
	vec2 off = abs(w - CAMERA_POSITION_WORLD.xz);
	VERTEX.y = coarse(w) - 60.0 * (1.0 - smoothstep(960.0, 1010.0, max(off.x, off.y)));
	wpos = vec3(w.x, VERTEX.y, w.y);
}

void fragment() {
	vec2 w = wpos.xz;
	float e = max(14.0, max(length(dFdx(wpos)), length(dFdy(wpos))) * 1.2);
	vec3 n = normalize(vec3(coarse(w - vec2(e, 0)) - coarse(w + vec2(e, 0)), 2.0 * e, coarse(w - vec2(0, e)) - coarse(w + vec2(0, e))));
	vec4 k = textureLod(wide_mask, wide_uv(w), 0.0);
	vec3 face = pow(abs(n), vec3(4.0));
	face /= face.x + face.y + face.z;
	vec3 r = texture(rock_c, wpos.zy * 0.0045).rgb * face.x + texture(rock_c, wpos.xz * 0.0045).rgb * face.y + texture(rock_c, wpos.xy * 0.0045).rgb * face.z;
	float grey = dot(r, vec3(0.33));
	float rough = fbm(w * 0.011) - 0.5, fine = fbm(w * 0.05 + 3.0) - 0.5;
	// Snow holds on ledges and gentle ground, and leaves the walls bare; strata show as lines of it
	float ledge = sin(wpos.y * 0.09 + rough * 9.0) * 0.05;
	float snow = smoothstep(0.50, 0.70, n.y + rough * 0.22 + fine * 0.16 + (grey - 0.35) * 0.35 + ledge);
	// Forest up to the tree line
	float wood = smoothstep(0.18, 0.55, k.g + rough * 0.25);
	vec3 c = mix(vec3(grey) * vec3(0.42, 0.44, 0.50), vec3(0.66, 0.70, 0.77), snow);
	c = mix(c, vec3(0.045, 0.06, 0.065) + 0.12 * smoothstep(0.1, 0.4, fine), wood * 0.85);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	n = normalize(n + vec3(rough, 0.0, fine) * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
