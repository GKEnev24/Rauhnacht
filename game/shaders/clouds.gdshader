shader_type canvas_item;
// The clouds over the map (tools/make_clouds.py, ui/cloudcover.gd). The colour of each one says how it is meant: red how pale it is, green when it sways, blue whether it is the cloud or its shade.
uniform float metre = 0.1;     // units of the screen to a metre
uniform vec3 disc = vec3(0.0); // cut round: middle and radius on the screen; none if the radius is 0
varying vec2 there;
varying vec4 how;

void vertex() {
	how = COLOR;
	VERTEX += vec2(sin(TIME * 0.21 + how.g * 40.0) * 34.0, sin(TIME * 0.16 + how.g * 70.0) * 14.0) * metre;
	there = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV, -0.4);
	vec3 deep = mix(vec3(0.10, 0.09, 0.10), vec3(0.55, 0.52, 0.50), t.r);
	vec3 pale = mix(vec3(0.15, 0.17, 0.25), vec3(0.88, 0.91, 0.95), t.r);
	COLOR = vec4(mix(vec3(0.10, 0.08, 0.14), mix(deep, pale, how.r), how.b), t.a * how.a);
	if (disc.z > 0.0) {
		COLOR.a *= 1.0 - smoothstep(disc.z - 2.5, disc.z - 1.0, distance(there, disc.xy));
		COLOR.rgb *= 1.0 - 0.35 * smoothstep(disc.z * 0.72, disc.z, distance(there, disc.xy));
	}
}
