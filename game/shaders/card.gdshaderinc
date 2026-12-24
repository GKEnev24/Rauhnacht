// Particles are flat cards. These turn them to the eye, or lay them along their flight.
vec3 card(mat4 model, mat4 view, vec3 v, float turn) {
	vec2 p = vec2(v.x * cos(turn) - v.y * sin(turn), v.x * sin(turn) + v.y * cos(turn));
	return (view * vec4(model[3].xyz, 1.0)).xyz + vec3(p.x * length(model[0].xyz), p.y * length(model[1].xyz), 0.0);
}
vec3 streak(mat4 model, mat4 view, vec3 v, float longer) {
	vec3 c = (view * vec4(model[3].xyz, 1.0)).xyz, along = (view * vec4(model[1].xyz, 0.0)).xyz;
	vec3 side = cross(along, c);
	return c + side / max(length(side), 0.0001) * length(model[0].xyz) * v.x + along * v.y * longer;
}
// 0 where the card touches what stands behind it, so that no straight cut shows
float soft(float z, vec2 screen, mat4 inv_proj, float here, float over) {
	vec4 back = inv_proj * vec4(screen * 2.0 - 1.0, z, 1.0);
	return clamp((here - back.z / back.w) / over, 0.0, 1.0);
}
