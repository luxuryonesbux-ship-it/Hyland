shader_type spatial;
render_mode diffuse_lambert;
global uniform float night;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float w = sin(wp.x * 0.7 + TIME) * 0.5 + sin(wp.z * 0.9 - TIME * 0.8) * 0.5 + sin((wp.x + wp.z) * 1.7 + TIME * 1.6) * 0.35;
	ALBEDO = mix(vec3(0.05, 0.13, 0.17), vec3(0.12, 0.26, 0.3), smoothstep(-0.6, 1.4, w)) * mix(1.0, 0.45, night);
	NORMAL = normalize(NORMAL + 0.06 * vec3(cos(wp.x * 0.7 + TIME), cos(wp.z * 0.9 - TIME), 0.0));
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
