shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// Grass tufts: sway in the wind, bend away from the player and shrink into the lawn at the edge of the ring.
uniform vec3 centre;
uniform float reach = 13.0;
varying vec3 c;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o.xz, centre.xz);
	float k = 1.0 - smoothstep(reach * 0.62, reach * 0.97, d);
	VERTEX *= k;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = UV.y;
	vec2 wind = vec2(sin(TIME * 1.7 + o.x * 0.55 + o.z * 0.3), cos(TIME * 1.3 + o.z * 0.6)) * 0.035 + vec2(sin(TIME * 5.0 + o.x * 3.0), 0.0) * 0.010;
	vec2 away = (o.xz - centre.xz) / max(d, 0.05) * smoothstep(1.0, 0.25, d) * 0.16;
	wp.xz += (wind + away) * t * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	c = pow(COLOR.rgb, vec3(2.2)) * mix(0.42, 1.28, t);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);     // both faces lit like the lawn below them
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
